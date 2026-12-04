import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { DataSource, type EntityManager, In, Repository } from 'typeorm';
import { decodeCursor, encodeCursor } from '../common/cursor.js';
import { isUniqueViolation } from '../common/db-errors.js';
import { NetworkService } from '../network/network.service.js';
import { PostsService } from '../posts/posts.service.js';
import { UsersService } from '../users/users.service.js';
import type {
  ConversationResponseDto,
  MessagePageDto,
  MessageResponseDto,
} from './dto/messaging.dto.js';
import {
  Conversation,
  ConversationMember,
  Message,
  type MessageType,
} from './messaging.entities.js';
import { messagingError } from './messaging.errors.js';
import { MessagingHub } from './messaging.hub.js';

/** Most conversations a list returns. */
const LIST_LIMIT = 200;

interface Draft {
  type: MessageType;
  body: string | null;
  postId: string | null;
}

@Injectable()
export class MessagingService {
  constructor(
    @InjectRepository(Conversation)
    private readonly conversations: Repository<Conversation>,
    @InjectRepository(ConversationMember)
    private readonly members: Repository<ConversationMember>,
    @InjectRepository(Message)
    private readonly messages: Repository<Message>,
    private readonly dataSource: DataSource,
    private readonly users: UsersService,
    private readonly network: NetworkService,
    private readonly posts: PostsService,
    private readonly hub: MessagingHub,
  ) {}

  /**
   * The caller's thread with `targetId`, created when the two have none.
   * Opening a thread sends nothing; the other side first hears of it with
   * the first message.
   */
  async open(
    userId: string,
    targetId: string,
  ): Promise<ConversationResponseDto> {
    if (userId === targetId) {
      throw messagingError(
        400,
        'conversation_self',
        'You cannot message yourself',
      );
    }
    const people = await this.users.summaries([targetId]);
    if (
      !people.has(targetId) ||
      (await this.network.hasBlocked(targetId, userId))
    ) {
      // Someone who blocked the caller looks like an account that is gone.
      throw messagingError(404, 'user_not_found', 'User not found');
    }
    const conversation = await this.findOrCreate(userId, targetId);
    return this.describeOne(conversation, userId);
  }

  /**
   * The caller's conversations with something in them, latest first.
   * `requests` holds the threads strangers started; they move to the inbox
   * once the caller accepts or answers.
   */
  async list(
    userId: string,
    box: 'inbox' | 'requests',
  ): Promise<ConversationResponseDto[]> {
    const rows = await this.conversations
      .createQueryBuilder('conversation')
      .innerJoin(
        ConversationMember,
        'member',
        'member.conversation_id = conversation.id AND member.user_id = :userId',
        { userId },
      )
      .where('member.state = :state', {
        state: box === 'requests' ? 'request' : 'active',
      })
      .andWhere('conversation.last_message_at IS NOT NULL')
      .andWhere(
        '(member.cleared_at IS NULL OR ' +
          'conversation.last_message_at > member.cleared_at)',
      )
      .orderBy('conversation.last_message_at', 'DESC')
      .limit(LIST_LIMIT)
      .getMany();
    return this.describe(rows, userId);
  }

  /** A page of the thread, newest first. */
  async page(
    userId: string,
    conversationId: string,
    limit: number,
    cursor: string | undefined,
  ): Promise<MessagePageDto> {
    const { member } = await this.requireMember(conversationId, userId);
    const builder = this.messages
      .createQueryBuilder('message')
      .where('message.conversation_id = :conversationId', { conversationId });
    if (member.clearedAt) {
      builder.andWhere('message.created_at > :clearedAt', {
        clearedAt: member.clearedAt,
      });
    }
    if (cursor !== undefined) {
      const after = decodeCursor(cursor);
      if (!after) {
        throw messagingError(
          400,
          'message_input_invalid',
          'The cursor is not valid',
        );
      }
      builder.andWhere(
        '(message.created_at, message.id) < (:createdAt, :id)',
        after,
      );
    }
    const rows = await builder
      .orderBy('message.created_at', 'DESC')
      .addOrderBy('message.id', 'DESC')
      .limit(limit + 1)
      .getMany();
    const items = rows.slice(0, limit);
    const last = items.at(-1);
    return {
      items: await this.toMessages(items, userId),
      nextCursor: rows.length > limit && last ? encodeCursor(last) : null,
    };
  }

  /** Sends a text message in a thread the caller belongs to. */
  async send(
    userId: string,
    conversationId: string,
    text: string,
  ): Promise<MessageResponseDto> {
    const { conversation } = await this.requireMember(conversationId, userId);
    const message = await this.deliver(conversation, userId, {
      type: 'text',
      body: text,
      postId: null,
    });
    return this.announce(conversation, message, userId);
  }

  /**
   * Puts a shared post into the sender's thread with each recipient. A
   * recipient the sender may not write to is skipped.
   */
  async sharePost(
    senderId: string,
    recipientIds: string[],
    postId: string,
  ): Promise<void> {
    for (const recipientId of recipientIds) {
      if (recipientId === senderId) {
        continue;
      }
      const conversation = await this.findOrCreate(senderId, recipientId);
      try {
        const message = await this.deliver(conversation, senderId, {
          type: 'post',
          body: null,
          postId,
        });
        await this.announce(conversation, message, senderId);
      } catch (error) {
        if (!isMessagingRefusal(error)) {
          throw error;
        }
      }
    }
  }

  /** Marks everything in the thread as read by the caller. */
  async markRead(userId: string, conversationId: string): Promise<void> {
    const { conversation, member } = await this.requireMember(
      conversationId,
      userId,
    );
    if (member.unreadCount === 0) {
      return;
    }
    await this.members.update(
      { conversationId, userId },
      { unreadCount: 0, lastReadAt: new Date() },
    );
    await this.notify(conversation, userId);
  }

  /** Moves a thread from the caller's request box to their inbox. */
  async accept(userId: string, conversationId: string): Promise<void> {
    const { conversation, member } = await this.requireMember(
      conversationId,
      userId,
    );
    if (member.state === 'active') {
      return;
    }
    await this.members.update({ conversationId, userId }, { state: 'active' });
    await this.notify(conversation, userId);
    await this.notify(conversation, peerOf(conversation, userId));
  }

  /**
   * Deletes the thread for the caller only: it leaves their list and its
   * messages so far are gone for them. A later message brings the thread
   * back, without the old ones.
   */
  async clear(userId: string, conversationId: string): Promise<void> {
    await this.requireMember(conversationId, userId);
    await this.members.update(
      { conversationId, userId },
      { clearedAt: () => 'now()', unreadCount: 0 },
    );
  }

  private async findOrCreate(a: string, b: string): Promise<Conversation> {
    const [userLowId, userHighId] = a < b ? [a, b] : [b, a];
    const existing = await this.conversations.findOneBy({
      userLowId,
      userHighId,
    });
    if (existing) {
      return existing;
    }
    const connected = await this.network.areConnected(a, b);
    try {
      return await this.dataSource.transaction(async (manager) => {
        const conversation = await manager.save(
          manager.create(Conversation, { userLowId, userHighId }),
        );
        await manager.insert(ConversationMember, [
          { conversationId: conversation.id, userId: a, state: 'active' },
          {
            conversationId: conversation.id,
            userId: b,
            // A stranger's thread waits in the request box.
            state: connected ? 'active' : 'request',
          },
        ]);
        return conversation;
      });
    } catch (error) {
      // Both sides opened the thread at the same moment.
      if (!isUniqueViolation(error)) {
        throw error;
      }
      return this.conversations.findOneByOrFail({ userLowId, userHighId });
    }
  }

  /**
   * Stores a message if the sender may write to the other side. People who
   * are connected, or whose thread the other side has accepted, write
   * freely. Anyone else gets one message; the next has to wait until the
   * other side accepts or answers. A block in either direction stops
   * everything.
   */
  private async deliver(
    conversation: Conversation,
    senderId: string,
    draft: Draft,
  ): Promise<Message> {
    const recipientId = peerOf(conversation, senderId);
    if (await this.network.isBlockedBetween(senderId, recipientId)) {
      throw notAllowed();
    }
    const connected = await this.network.areConnected(senderId, recipientId);

    return this.dataSource.transaction(async (manager) => {
      // One message at a time per thread, so that the single message a
      // stranger may send cannot be doubled by sending two at once.
      await manager
        .createQueryBuilder(Conversation, 'conversation')
        .setLock('pessimistic_write')
        .where('conversation.id = :id', { id: conversation.id })
        .getOneOrFail();

      const recipient = await manager.findOneByOrFail(ConversationMember, {
        conversationId: conversation.id,
        userId: recipientId,
      });
      if (
        !connected &&
        recipient.state === 'request' &&
        (await this.hasWritten(manager, conversation.id, senderId))
      ) {
        throw messagingError(
          403,
          'message_request_pending',
          'Wait until your first message is accepted',
        );
      }

      const saved = await manager.save(
        manager.create(Message, {
          conversationId: conversation.id,
          senderId,
          ...draft,
        }),
      );
      // Reload for the stored, millisecond-precise timestamp.
      const message = await manager.findOneByOrFail(Message, { id: saved.id });
      await manager.update(
        Conversation,
        { id: conversation.id },
        { lastMessageAt: message.createdAt },
      );
      // Writing is also the sender's answer to a waiting request.
      await manager.update(
        ConversationMember,
        { conversationId: conversation.id, userId: senderId },
        { state: 'active' },
      );
      await manager.update(
        ConversationMember,
        { conversationId: conversation.id, userId: recipientId },
        {
          unreadCount: () => 'unread_count + 1',
          ...(connected ? { state: 'active' as const } : {}),
        },
      );
      return message;
    });
  }

  private hasWritten(
    manager: EntityManager,
    conversationId: string,
    senderId: string,
  ): Promise<boolean> {
    return manager.existsBy(Message, { conversationId, senderId });
  }

  /** Tells both sides about a new message; returns the sender's copy. */
  private async announce(
    conversation: Conversation,
    message: Message,
    senderId: string,
  ): Promise<MessageResponseDto> {
    const fresh = await this.conversations.findOneByOrFail({
      id: conversation.id,
    });
    let own: MessageResponseDto | undefined;
    for (const userId of [senderId, peerOf(conversation, senderId)]) {
      const [dto] = await this.toMessages([message], userId);
      if (!dto) {
        continue;
      }
      if (userId === senderId) {
        own = dto;
      }
      this.hub.emit(userId, {
        type: 'conversation',
        conversation: await this.describeOne(fresh, userId),
        message: dto,
      });
    }
    if (!own) {
      throw new Error('A stored message has no representation');
    }
    return own;
  }

  /** Tells `userId`'s devices that the thread changed. */
  private async notify(
    conversation: Conversation,
    userId: string,
  ): Promise<void> {
    if (!this.hub.isOnline(userId)) {
      return;
    }
    const fresh = await this.conversations.findOneByOrFail({
      id: conversation.id,
    });
    this.hub.emit(userId, {
      type: 'conversation',
      conversation: await this.describeOne(fresh, userId),
      message: null,
    });
  }

  private async requireMember(
    conversationId: string,
    userId: string,
  ): Promise<{ conversation: Conversation; member: ConversationMember }> {
    const member = await this.members.findOneBy({ conversationId, userId });
    const conversation = member
      ? await this.conversations.findOneBy({ id: conversationId })
      : null;
    if (!member || !conversation) {
      throw messagingError(
        404,
        'conversation_not_found',
        'Conversation not found',
      );
    }
    return { conversation, member };
  }

  private async describeOne(
    conversation: Conversation,
    userId: string,
  ): Promise<ConversationResponseDto> {
    const [dto] = await this.describe([conversation], userId);
    if (!dto) {
      throw messagingError(404, 'user_not_found', 'User not found');
    }
    return dto;
  }

  /**
   * Builds the caller's view of each conversation. Threads whose other
   * side is no longer an active account are left out.
   */
  private async describe(
    conversations: Conversation[],
    userId: string,
  ): Promise<ConversationResponseDto[]> {
    if (conversations.length === 0) {
      return [];
    }
    const ids = conversations.map((conversation) => conversation.id);
    const members = await this.members.findBy({ conversationId: In(ids) });
    const memberOf = (conversationId: string, memberId: string) =>
      members.find(
        (row) =>
          row.conversationId === conversationId && row.userId === memberId,
      );
    const peers = await this.users.summaries(
      conversations.map((conversation) => peerOf(conversation, userId)),
    );
    const hidden = new Set(await this.network.hiddenIds(userId));
    const connected = new Set(await this.network.connectedIds(userId));

    const latest = await this.messages
      .createQueryBuilder('message')
      .distinctOn(['message.conversation_id'])
      .where('message.conversation_id IN (:...ids)', { ids })
      .orderBy('message.conversation_id')
      .addOrderBy('message.created_at', 'DESC')
      .addOrderBy('message.id', 'DESC')
      .getMany();
    const visible = latest.filter((message) => {
      const clearedAt = memberOf(message.conversationId, userId)?.clearedAt;
      return !clearedAt || message.createdAt > clearedAt;
    });
    const lastMessages = new Map(
      (await this.toMessages(visible, userId)).map((message) => [
        message.conversationId,
        message,
      ]),
    );

    const result: ConversationResponseDto[] = [];
    for (const conversation of conversations) {
      const peerId = peerOf(conversation, userId);
      const peer = peers.get(peerId);
      const own = memberOf(conversation.id, userId);
      const other = memberOf(conversation.id, peerId);
      if (!peer || !own || !other) {
        continue;
      }
      const waiting =
        !connected.has(peerId) &&
        other.state === 'request' &&
        (await this.hasWritten(
          this.dataSource.manager,
          conversation.id,
          userId,
        ));
      result.push({
        id: conversation.id,
        peer,
        state: own.state,
        unreadCount: own.unreadCount,
        lastMessage: lastMessages.get(conversation.id) ?? null,
        canSend: !hidden.has(peerId) && !waiting,
        awaitingAcceptance: waiting,
      });
    }
    return result;
  }

  private async toMessages(
    rows: Message[],
    viewerId: string,
  ): Promise<MessageResponseDto[]> {
    const posts = await this.posts.findManyVisible(
      rows.flatMap((row) => row.postId ?? []),
      viewerId,
    );
    return rows.map((row) => ({
      id: row.id,
      conversationId: row.conversationId,
      senderId: row.senderId,
      type: row.type,
      text: row.body,
      post: row.postId === null ? null : (posts.get(row.postId) ?? null),
      createdAt: row.createdAt.toISOString(),
    }));
  }
}

function peerOf(conversation: Conversation, userId: string): string {
  return conversation.userLowId === userId
    ? conversation.userHighId
    : conversation.userLowId;
}

function notAllowed() {
  return messagingError(
    403,
    'message_not_allowed',
    'You cannot message this user',
  );
}

/** True for the errors that mean "this sender may not write here". */
function isMessagingRefusal(error: unknown): boolean {
  if (!(error instanceof Error) || !('getResponse' in error)) {
    return false;
  }
  const body = (error as { getResponse(): unknown }).getResponse();
  const code =
    typeof body === 'object' && body !== null && 'code' in body
      ? body.code
      : undefined;
  return code === 'message_not_allowed' || code === 'message_request_pending';
}
