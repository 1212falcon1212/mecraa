import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import {
  DataSource,
  type EntityManager,
  In,
  IsNull,
  Repository,
} from 'typeorm';
import { decodeCursor, encodeCursor } from '../common/cursor.js';
import { isUniqueViolation } from '../common/db-errors.js';
import { MediaService } from '../media/media.service.js';
import { NetworkService } from '../network/network.service.js';
import { PostsService } from '../posts/posts.service.js';
import { StoriesService } from '../stories/stories.service.js';
import { UsersService } from '../users/users.service.js';
import type {
  ConversationResponseDto,
  MessagePageDto,
  MessageResponseDto,
  SendMessageDto,
  ReplyToStoryDto,
} from './dto/messaging.dto.js';
import {
  Conversation,
  ConversationMember,
  Message,
  type MessageType,
  STORY_HEART,
} from './messaging.entities.js';
import { messagingError } from './messaging.errors.js';
import { PushService } from '../notifications/push.service.js';
import { RealtimeHub } from '../realtime/realtime.hub.js';
import type { ConversationEvent } from './messaging.events.js';
import { PresenceService } from './presence.service.js';

/** Most conversations a list returns. */
const LIST_LIMIT = 200;

interface Draft {
  type: MessageType;
  body: string | null;
  postId: string | null;
  storyId?: string;
  mediaId?: string;
  viewOnce?: boolean;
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
    private readonly stories: StoriesService,
    private readonly media: MediaService,
    private readonly hub: RealtimeHub,
    private readonly pushes: PushService,
    private readonly presence: PresenceService,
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

  /**
   * Sends a text, or a photo or video the caller uploaded, in a thread
   * they belong to.
   */
  async send(
    userId: string,
    conversationId: string,
    dto: SendMessageDto,
  ): Promise<MessageResponseDto> {
    const { conversation } = await this.requireMember(conversationId, userId);
    if ((dto.text === undefined) === (dto.mediaId === undefined)) {
      throw inputInvalid('Send either text or mediaId');
    }
    if (dto.mediaId === undefined) {
      if (dto.viewOnce) {
        throw inputInvalid('Only a photo or a video can be view-once');
      }
      const message = await this.deliver(conversation, userId, {
        type: 'text',
        body: dto.text!,
        postId: null,
      });
      return this.announce(conversation, message, userId);
    }

    const asset = await this.media.findOwned(dto.mediaId, userId);
    if (!asset || (await this.posts.usesMedia(asset.id))) {
      throw mediaInvalid();
    }
    if (asset.status !== 'ready') {
      throw messagingError(
        409,
        'media_processing',
        'The video is not ready yet or could not be processed',
      );
    }
    if (!(await this.media.claim(asset.id, userId))) {
      throw mediaInvalid();
    }
    let message: Message;
    try {
      message = await this.deliver(conversation, userId, {
        type: asset.kind === 'video' ? 'video' : 'photo',
        body: null,
        postId: null,
        mediaId: asset.id,
        viewOnce: dto.viewOnce === true,
      });
    } catch (error) {
      await this.media.release(asset.id);
      throw error;
    }
    return this.announce(conversation, message, userId);
  }

  /**
   * Hands the recipient the file of a view-once message, a single time:
   * the message is marked opened and the file leaves storage for good.
   */
  async openOnce(
    userId: string,
    conversationId: string,
    messageId: string,
  ): Promise<{ body: Buffer; mimeType: string }> {
    const { conversation, member } = await this.requireMember(
      conversationId,
      userId,
    );
    const message = await this.messages.findOneBy({
      id: messageId,
      conversationId,
      viewOnce: true,
    });
    if (
      !message ||
      message.senderId === userId ||
      (member.clearedAt && message.createdAt <= member.clearedAt)
    ) {
      throw messagingError(404, 'message_not_found', 'Message not found');
    }
    // Only one of several simultaneous requests gets past this line.
    const marked = await this.messages.update(
      { id: messageId, openedAt: IsNull() },
      { openedAt: () => 'now()' },
    );
    const asset =
      marked.affected === 1 && message.mediaId !== null
        ? (await this.media.findByIds([message.mediaId])).get(message.mediaId)
        : undefined;
    if (!asset) {
      throw messagingError(
        410,
        'message_already_opened',
        'This message has already been opened',
      );
    }
    let file: { body: Buffer; mimeType: string };
    try {
      file = await this.media.read(asset);
    } catch (error) {
      // Nothing was handed out, so it can still be opened.
      await this.messages.update({ id: messageId }, { openedAt: null });
      throw error;
    }
    await this.media.remove(asset.id);

    const opened = await this.messages.findOneByOrFail({ id: messageId });
    for (const memberId of [userId, peerOf(conversation, userId)]) {
      const [dto] = await this.toMessages([opened], memberId);
      if (dto && this.hub.isOnline(memberId)) {
        this.hub.emit(memberId, {
          type: 'conversation',
          conversation: await this.describeOne(conversation, memberId),
          message: dto,
        } satisfies ConversationEvent);
      }
    }
    return file;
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

  /**
   * Answers a story with words or a heart. The answer arrives as a message
   * in the thread with the story's author, under the same rules as any
   * other message: a stranger's first one waits in the request box.
   */
  async replyToStory(
    senderId: string,
    storyId: string,
    dto: ReplyToStoryDto,
  ): Promise<MessageResponseDto> {
    if ((dto.text === undefined) === (dto.reaction === undefined)) {
      throw inputInvalid('Send either text or reaction');
    }
    // Hidden and ended stories are reported as not existing.
    const story = await this.stories.requireVisible(storyId, senderId);
    if (story.authorId === senderId) {
      throw inputInvalid('You cannot answer your own story');
    }
    const conversation = await this.findOrCreate(senderId, story.authorId);
    const message = await this.deliver(conversation, senderId, {
      type: 'story',
      body: dto.text ?? STORY_HEART,
      postId: null,
      storyId: story.id,
    });
    return this.announce(conversation, message, senderId);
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
      const described = await this.describeOne(fresh, userId);
      this.hub.emit(userId, {
        type: 'conversation',
        conversation: described,
        message: dto,
      } satisfies ConversationEvent);
      if (userId !== senderId) {
        // Messages are not listed in the notification centre; a phone that
        // does not have the app open is told by a push.
        await this.pushes.push({
          recipientId: userId,
          actorId: senderId,
          kind: described.state === 'request' ? 'message_request' : 'message',
          conversationId: conversation.id,
        });
      }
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
    } satisfies ConversationEvent);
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
    const online = await this.presence.onlineAmong(userId, [...peers.keys()]);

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
        peerOnline: online.has(peerId),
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
    const assets = await this.media.findByIds(
      rows.flatMap((row) => (row.viewOnce ? [] : (row.mediaId ?? []))),
    );
    const stories = await this.stories.findManyVisible(
      rows.flatMap((row) => row.storyId ?? []),
      viewerId,
    );
    return rows.map((row) => {
      const asset = row.mediaId === null ? undefined : assets.get(row.mediaId);
      return {
        id: row.id,
        conversationId: row.conversationId,
        senderId: row.senderId,
        type: row.type,
        text: row.body,
        media: asset ? this.media.toResponse(asset) : null,
        viewOnce: row.viewOnce,
        opened: row.openedAt !== null,
        post: row.postId === null ? null : (posts.get(row.postId) ?? null),
        story: row.storyId === null ? null : (stories.get(row.storyId) ?? null),
        createdAt: row.createdAt.toISOString(),
      };
    });
  }
}

function peerOf(conversation: Conversation, userId: string): string {
  return conversation.userLowId === userId
    ? conversation.userHighId
    : conversation.userLowId;
}

function inputInvalid(message: string) {
  return messagingError(400, 'message_input_invalid', message);
}

function mediaInvalid() {
  return messagingError(
    400,
    'media_invalid',
    'The media does not exist, is not yours or is already used',
  );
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
