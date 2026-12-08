import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
  StreamableFile,
  UseGuards,
} from '@nestjs/common';
import { AccessTokenGuard } from '../auth/access-token.guard.js';
import type { AuthContext } from '../auth/auth-context.js';
import { CurrentAuth } from '../auth/current-auth.decorator.js';
import { SharePostDto } from '../engagement/dto/engagement.dto.js';
import { engagementError } from '../engagement/engagement.errors.js';
import { EngagementService } from '../engagement/engagement.service.js';
import type { PostResponseDto } from '../posts/dto/post-response.dto.js';
import { postError } from '../posts/posts.errors.js';
import { PostsService } from '../posts/posts.service.js';
import { storyError } from '../stories/stories.errors.js';
import {
  ConversationListQueryDto,
  type ConversationResponseDto,
  type MessagePageDto,
  MessagePageQueryDto,
  type MessageResponseDto,
  OpenConversationDto,
  ReplyToStoryDto,
  SendMessageDto,
} from './dto/messaging.dto.js';
import { messagingError } from './messaging.errors.js';
import { MessagingService } from './messaging.service.js';

const conversationId = () =>
  new ParseUUIDPipe({
    exceptionFactory: () =>
      messagingError(404, 'conversation_not_found', 'Conversation not found'),
  });
const messageId = () =>
  new ParseUUIDPipe({
    exceptionFactory: () =>
      messagingError(404, 'message_not_found', 'Message not found'),
  });
const postId = () =>
  new ParseUUIDPipe({
    exceptionFactory: () => postError(404, 'post_not_found', 'Post not found'),
  });
const storyId = () =>
  new ParseUUIDPipe({
    exceptionFactory: () =>
      storyError(404, 'story_not_found', 'Story not found'),
  });
const recipientId = () =>
  new ParseUUIDPipe({
    exceptionFactory: () =>
      engagementError(404, 'share_not_found', 'Share not found'),
  });

@Controller('conversations')
@UseGuards(AccessTokenGuard)
export class ConversationsController {
  constructor(private readonly messaging: MessagingService) {}

  @Get()
  list(
    @CurrentAuth() auth: AuthContext,
    @Query() query: ConversationListQueryDto,
  ): Promise<ConversationResponseDto[]> {
    return this.messaging.list(auth.userId, query.box);
  }

  /** The caller's thread with a user; created if they have none yet. */
  @Post()
  @HttpCode(200)
  open(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: OpenConversationDto,
  ): Promise<ConversationResponseDto> {
    return this.messaging.open(auth.userId, dto.userId);
  }

  @Get(':conversationId/messages')
  messages(
    @CurrentAuth() auth: AuthContext,
    @Param('conversationId', conversationId()) id: string,
    @Query() query: MessagePageQueryDto,
  ): Promise<MessagePageDto> {
    return this.messaging.page(auth.userId, id, query.limit, query.cursor);
  }

  @Post(':conversationId/messages')
  send(
    @CurrentAuth() auth: AuthContext,
    @Param('conversationId', conversationId()) id: string,
    @Body() dto: SendMessageDto,
  ): Promise<MessageResponseDto> {
    return this.messaging.send(auth.userId, id, dto);
  }

  /**
   * The file of a view-once message, for its recipient and a single time.
   * The file is removed from storage with this answer.
   */
  @Post(':conversationId/messages/:messageId/open')
  @HttpCode(200)
  async openOnce(
    @CurrentAuth() auth: AuthContext,
    @Param('conversationId', conversationId()) id: string,
    @Param('messageId', messageId()) message: string,
  ): Promise<StreamableFile> {
    const file = await this.messaging.openOnce(auth.userId, id, message);
    return new StreamableFile(file.body, {
      type: file.mimeType,
      length: file.body.length,
    });
  }

  @Post(':conversationId/read')
  @HttpCode(204)
  read(
    @CurrentAuth() auth: AuthContext,
    @Param('conversationId', conversationId()) id: string,
  ): Promise<void> {
    return this.messaging.markRead(auth.userId, id);
  }

  /** Accepts a thread waiting in the caller's request box. */
  @Post(':conversationId/accept')
  @HttpCode(204)
  accept(
    @CurrentAuth() auth: AuthContext,
    @Param('conversationId', conversationId()) id: string,
  ): Promise<void> {
    return this.messaging.accept(auth.userId, id);
  }

  /** Deletes the thread for the caller only. */
  @Delete(':conversationId')
  @HttpCode(204)
  clear(
    @CurrentAuth() auth: AuthContext,
    @Param('conversationId', conversationId()) id: string,
  ): Promise<void> {
    return this.messaging.clear(auth.userId, id);
  }
}

/**
 * Sharing a post with connections. The share counts as engagement and the
 * post arrives as a message, which is why the routes live here: messaging
 * depends on posts, not the other way round.
 */
@Controller('posts/:postId/shares')
@UseGuards(AccessTokenGuard)
export class PostSharesController {
  constructor(
    private readonly posts: PostsService,
    private readonly engagement: EngagementService,
    private readonly messaging: MessagingService,
  ) {}

  /**
   * Sends the post to some of the caller's connections. Only public posts
   * can be passed on, so a share never shows a post to someone the author
   * did not open it to.
   */
  @Post()
  @HttpCode(200)
  async share(
    @CurrentAuth() auth: AuthContext,
    @Param('postId', postId()) id: string,
    @Body() dto: SharePostDto,
  ): Promise<PostResponseDto> {
    const post = await this.posts.requireVisible(id, auth.userId);
    if (post.visibility !== 'public') {
      throw engagementError(
        403,
        'share_not_allowed',
        'Only public posts can be shared',
      );
    }
    await this.engagement.share(post, auth.userId, dto.recipientIds);
    await this.messaging.sharePost(auth.userId, dto.recipientIds, post.id);
    return this.posts.findVisible(id, auth.userId);
  }

  /** Takes back the share's engagement; the message that was sent stays. */
  @Delete(':recipientId')
  async unshare(
    @CurrentAuth() auth: AuthContext,
    @Param('postId', postId()) id: string,
    @Param('recipientId', recipientId()) recipient: string,
  ): Promise<PostResponseDto> {
    const post = await this.posts.requireVisible(id, auth.userId);
    await this.engagement.unshare(post, auth.userId, recipient);
    return this.posts.findVisible(id, auth.userId);
  }
}

/**
 * Answering a story. The answer arrives as a message, which is why the
 * route lives here: messaging depends on stories, not the other way round.
 */
@Controller('stories/:storyId/replies')
@UseGuards(AccessTokenGuard)
export class StoryRepliesController {
  constructor(private readonly messaging: MessagingService) {}

  @Post()
  reply(
    @CurrentAuth() auth: AuthContext,
    @Param('storyId', storyId()) id: string,
    @Body() dto: ReplyToStoryDto,
  ): Promise<MessageResponseDto> {
    return this.messaging.replyToStory(auth.userId, id, dto);
  }
}
