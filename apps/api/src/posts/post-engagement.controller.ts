import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Put,
  Query,
  UseGuards,
} from '@nestjs/common';
import { AccessTokenGuard } from '../auth/access-token.guard.js';
import type { AuthContext } from '../auth/auth-context.js';
import { CurrentAuth } from '../auth/current-auth.decorator.js';
import {
  type CommentPageDto,
  CommentPageQueryDto,
  type CommentResponseDto,
  CreateCommentDto,
  SharePostDto,
} from '../engagement/dto/engagement.dto.js';
import { engagementError } from '../engagement/engagement.errors.js';
import { EngagementService } from '../engagement/engagement.service.js';
import { NetworkService } from '../network/network.service.js';
import type { PostResponseDto } from './dto/post-response.dto.js';
import { postError } from './posts.errors.js';
import { PostsService } from './posts.service.js';

const postId = () =>
  new ParseUUIDPipe({
    exceptionFactory: () => postError(404, 'post_not_found', 'Post not found'),
  });
const commentId = () =>
  new ParseUUIDPipe({
    exceptionFactory: () =>
      engagementError(404, 'comment_not_found', 'Comment not found'),
  });
const recipientId = () =>
  new ParseUUIDPipe({
    exceptionFactory: () =>
      engagementError(404, 'share_not_found', 'Share not found'),
  });

/**
 * Likes, comments and shares of a post. Every route first makes sure the
 * caller may see the post; what happens then is the engagement module's.
 */
@Controller('posts/:postId')
@UseGuards(AccessTokenGuard)
export class PostEngagementController {
  constructor(
    private readonly posts: PostsService,
    private readonly engagement: EngagementService,
    private readonly network: NetworkService,
  ) {}

  @Put('like')
  async like(
    @CurrentAuth() auth: AuthContext,
    @Param('postId', postId()) id: string,
  ): Promise<PostResponseDto> {
    const post = await this.posts.requireVisible(id, auth.userId);
    await this.engagement.like(post, auth.userId);
    return this.posts.findVisible(id, auth.userId);
  }

  @Delete('like')
  async unlike(
    @CurrentAuth() auth: AuthContext,
    @Param('postId', postId()) id: string,
  ): Promise<PostResponseDto> {
    const post = await this.posts.requireVisible(id, auth.userId);
    await this.engagement.unlike(post, auth.userId);
    return this.posts.findVisible(id, auth.userId);
  }

  @Get('comments')
  async comments(
    @CurrentAuth() auth: AuthContext,
    @Param('postId', postId()) id: string,
    @Query() query: CommentPageQueryDto,
  ): Promise<CommentPageDto> {
    await this.posts.requireVisible(id, auth.userId);
    // Comments by people on the other side of a block stay out of sight.
    return this.engagement.listComments(
      id,
      query.limit,
      query.cursor,
      await this.network.hiddenIds(auth.userId),
    );
  }

  @Post('comments')
  async addComment(
    @CurrentAuth() auth: AuthContext,
    @Param('postId', postId()) id: string,
    @Body() dto: CreateCommentDto,
  ): Promise<CommentResponseDto> {
    const post = await this.posts.requireVisible(id, auth.userId);
    if (!post.commentsEnabled) {
      throw engagementError(
        403,
        'comments_disabled',
        'Comments are turned off for this post',
      );
    }
    return this.engagement.addComment(post, auth.userId, dto.text);
  }

  @Delete('comments/:commentId')
  @HttpCode(204)
  async removeComment(
    @CurrentAuth() auth: AuthContext,
    @Param('postId', postId()) id: string,
    @Param('commentId', commentId()) comment: string,
  ): Promise<void> {
    const post = await this.posts.requireVisible(id, auth.userId);
    await this.engagement.removeComment(post, auth.userId, comment);
  }

  /**
   * Sends the post to some of the caller's connections. Only public posts
   * can be passed on, so a share never shows a post to someone the author
   * did not open it to.
   */
  @Post('shares')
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
    return this.posts.findVisible(id, auth.userId);
  }

  @Delete('shares/:recipientId')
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
