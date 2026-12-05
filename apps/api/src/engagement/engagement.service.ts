import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectRepository } from '@nestjs/typeorm';
import { DataSource, type EntityManager, In, Repository } from 'typeorm';
import { decodeCursor, encodeCursor } from '../common/cursor.js';
import type { EnvironmentVariables } from '../config/env.validation.js';
import { NetworkService } from '../network/network.service.js';
import {
  notificationKey,
  NotificationsService,
} from '../notifications/notifications.service.js';
import { UsersService } from '../users/users.service.js';
import type {
  CommentPageDto,
  CommentResponseDto,
  PostEngagementDto,
  PostRef,
} from './dto/engagement.dto.js';
import { engagementError } from './engagement.errors.js';
import {
  Comment,
  EngagementEvent,
  type EngagementKind,
  Like,
  Share,
} from './entities/engagement.entities.js';

interface CountRow {
  post_id: string;
  count: string;
}

/**
 * Likes, comments and shares, and the score they earn a post's author.
 *
 * Every interaction and every undoing is written to `engagement_events`.
 * An event carries the points it moved: a person's first like, first
 * comment and first share on a post earn the author the configured points;
 * taking the last one of a kind back returns exactly what it earned.
 * Interactions with one's own post are recorded with zero points.
 */
@Injectable()
export class EngagementService {
  constructor(
    @InjectRepository(Like) private readonly likes: Repository<Like>,
    @InjectRepository(Comment) private readonly comments: Repository<Comment>,
    @InjectRepository(Share) private readonly shares: Repository<Share>,
    @InjectRepository(EngagementEvent)
    private readonly events: Repository<EngagementEvent>,
    private readonly dataSource: DataSource,
    private readonly users: UsersService,
    private readonly network: NetworkService,
    private readonly config: ConfigService<EnvironmentVariables, true>,
    private readonly notifications: NotificationsService,
  ) {}

  /** Liking twice is the same as liking once. */
  async like(post: PostRef, userId: string): Promise<void> {
    const liked = await this.dataSource.transaction(async (manager) => {
      await this.serialize(manager, post.id, userId);
      const result = await manager
        .createQueryBuilder()
        .insert()
        .into(Like)
        .values({ postId: post.id, userId })
        .orIgnore()
        .execute();
      if (!inserted(result.raw)) {
        return false;
      }
      await this.record(manager, post, userId, 'like', false, true);
      return true;
    });
    if (liked) {
      await this.notifications.add({
        recipientId: post.authorId,
        actorId: userId,
        type: 'like',
        key: notificationKey.like(post.id),
        postId: post.id,
      });
    }
  }

  async unlike(post: PostRef, userId: string): Promise<void> {
    await this.dataSource.transaction(async (manager) => {
      await this.serialize(manager, post.id, userId);
      const result = await manager.delete(Like, { postId: post.id, userId });
      if (result.affected === 1) {
        await this.record(manager, post, userId, 'like', true, false);
      }
    });
    await this.notifications.retract(
      post.authorId,
      notificationKey.like(post.id),
      userId,
    );
  }

  async addComment(
    post: PostRef,
    userId: string,
    text: string,
  ): Promise<CommentResponseDto> {
    const comment = await this.dataSource.transaction(async (manager) => {
      await this.serialize(manager, post.id, userId);
      const saved = await manager.save(
        manager.create(Comment, {
          postId: post.id,
          authorId: userId,
          body: text,
        }),
      );
      await this.record(manager, post, userId, 'comment', false, true);
      return saved;
    });
    await this.notifications.add({
      recipientId: post.authorId,
      actorId: userId,
      type: 'comment',
      key: notificationKey.comment(comment.id),
      postId: post.id,
      commentId: comment.id,
      preview: text,
    });
    const [response] = await this.toComments([comment]);
    if (!response) {
      throw commentNotFound();
    }
    return response;
  }

  /** A comment can be removed by whoever wrote it and by the post's author. */
  async removeComment(
    post: PostRef,
    userId: string,
    commentId: string,
  ): Promise<void> {
    const comment = await this.comments.findOneBy({
      id: commentId,
      postId: post.id,
    });
    if (!comment || (comment.authorId !== userId && post.authorId !== userId)) {
      throw commentNotFound();
    }
    await this.dataSource.transaction(async (manager) => {
      await this.serialize(manager, post.id, comment.authorId);
      const result = await manager.delete(Comment, { id: comment.id });
      if (result.affected !== 1) {
        throw commentNotFound();
      }
      const left = await manager.countBy(Comment, {
        postId: post.id,
        authorId: comment.authorId,
      });
      await this.record(
        manager,
        post,
        comment.authorId,
        'comment',
        true,
        left > 0,
      );
    });
    // The notification went with the comment.
    await this.notifications.announce(post.authorId);
  }

  /**
   * Sends the post to connections of `userId`. People it was already sent
   * to are skipped. Returns how many it was newly sent to.
   */
  async share(
    post: PostRef,
    userId: string,
    recipientIds: string[],
  ): Promise<number> {
    const connected = new Set(await this.network.connectedIds(userId));
    if (recipientIds.some((id) => !connected.has(id))) {
      throw engagementError(
        400,
        'share_recipient_invalid',
        'You can share only with your connections',
      );
    }
    const sent = await this.dataSource.transaction(async (manager) => {
      await this.serialize(manager, post.id, userId);
      let sent = 0;
      for (const recipientId of recipientIds) {
        const result = await manager
          .createQueryBuilder()
          .insert()
          .into(Share)
          .values({ postId: post.id, senderId: userId, recipientId })
          .orIgnore()
          .execute();
        if (inserted(result.raw)) {
          sent += 1;
          await this.record(manager, post, userId, 'share', false, true);
        }
      }
      return sent;
    });
    if (sent > 0) {
      await this.notifications.add({
        recipientId: post.authorId,
        actorId: userId,
        type: 'share',
        key: notificationKey.share(post.id, userId),
        postId: post.id,
      });
    }
    return sent;
  }

  async unshare(
    post: PostRef,
    userId: string,
    recipientId: string,
  ): Promise<void> {
    const left = await this.dataSource.transaction(async (manager) => {
      await this.serialize(manager, post.id, userId);
      const result = await manager.delete(Share, {
        postId: post.id,
        senderId: userId,
        recipientId,
      });
      if (result.affected !== 1) {
        throw engagementError(404, 'share_not_found', 'Share not found');
      }
      const left = await manager.countBy(Share, {
        postId: post.id,
        senderId: userId,
      });
      await this.record(manager, post, userId, 'share', true, left > 0);
      return left;
    });
    if (left === 0) {
      await this.notifications.retract(
        post.authorId,
        notificationKey.share(post.id, userId),
        userId,
      );
    }
  }

  /** Comments on a post, oldest first. */
  async listComments(
    postId: string,
    limit: number,
    cursor: string | undefined,
    hiddenAuthorIds: string[] = [],
  ): Promise<CommentPageDto> {
    const builder = this.comments
      .createQueryBuilder('comment')
      .where('comment.post_id = :postId', { postId });
    if (hiddenAuthorIds.length > 0) {
      builder.andWhere('comment.author_id NOT IN (:...hiddenAuthorIds)', {
        hiddenAuthorIds,
      });
    }
    if (cursor !== undefined) {
      const after = decodeCursor(cursor);
      if (!after) {
        throw engagementError(
          400,
          'comment_input_invalid',
          'The cursor is not valid',
        );
      }
      builder.andWhere(
        '(comment.created_at, comment.id) > (:createdAt, :id)',
        after,
      );
    }
    const rows = await builder
      .orderBy('comment.created_at', 'ASC')
      .addOrderBy('comment.id', 'ASC')
      .limit(limit + 1)
      .getMany();
    const page = rows.slice(0, limit);
    const last = page.at(-1);
    return {
      items: await this.toComments(page),
      nextCursor: rows.length > limit && last ? encodeCursor(last) : null,
    };
  }

  /** Counters and the viewer's own state for each of the posts. */
  async summarize(
    postIds: string[],
    viewerId: string,
  ): Promise<Map<string, PostEngagementDto>> {
    const result = new Map<string, PostEngagementDto>();
    if (postIds.length === 0) {
      return result;
    }
    for (const id of postIds) {
      result.set(id, {
        likeCount: 0,
        commentCount: 0,
        shareCount: 0,
        likedByMe: false,
      });
    }
    const count = (table: string): Promise<CountRow[]> =>
      this.dataSource.query(
        `SELECT post_id, count(*) AS count FROM ${table}
          WHERE post_id = ANY($1) GROUP BY post_id`,
        [postIds],
      );
    const [likes, comments, shares, mine] = await Promise.all([
      count('likes'),
      count('comments'),
      count('shares'),
      this.likes.findBy({ postId: In(postIds), userId: viewerId }),
    ]);
    for (const row of likes) {
      result.get(row.post_id)!.likeCount = Number(row.count);
    }
    for (const row of comments) {
      result.get(row.post_id)!.commentCount = Number(row.count);
    }
    for (const row of shares) {
      result.get(row.post_id)!.shareCount = Number(row.count);
    }
    for (const like of mine) {
      result.get(like.postId)!.likedByMe = true;
    }
    return result;
  }

  /** The user's score as the events say it is. */
  async deriveScore(userId: string): Promise<number> {
    const [row]: { score: string }[] = await this.dataSource.query(
      `SELECT COALESCE(SUM(points), 0) AS score
         FROM engagement_events WHERE recipient_id = $1`,
      [userId],
    );
    return Number(row?.score ?? 0);
  }

  /** Rebuilds the cached score from the events and returns it. */
  async recomputeScore(userId: string): Promise<number> {
    const score = await this.deriveScore(userId);
    await this.users.setEngagementScore(userId, score);
    return score;
  }

  /**
   * Writes the event and moves the author's score by what it is worth.
   * `stillActive` says whether the actor has an interaction of this kind on
   * the post once the change is made.
   */
  private async record(
    manager: EntityManager,
    post: PostRef,
    actorId: string,
    kind: EngagementKind,
    undo: boolean,
    stillActive: boolean,
  ): Promise<void> {
    let points = 0;
    if (actorId !== post.authorId) {
      const [row]: { held: string }[] = await manager.query(
        `SELECT COALESCE(SUM(points), 0) AS held FROM engagement_events
          WHERE post_id = $1 AND actor_id = $2 AND kind = $3`,
        [post.id, actorId, kind],
      );
      const held = Number(row?.held ?? 0);
      if (!undo && held === 0) {
        points = this.weight(kind);
      } else if (undo && !stillActive) {
        points = -held;
      }
    }
    await manager.insert(EngagementEvent, {
      recipientId: post.authorId,
      actorId,
      postId: post.id,
      kind,
      undo,
      points,
    });
    if (points !== 0) {
      await this.users.adjustEngagementScore(post.authorId, points, manager);
    }
  }

  /** Makes one person's changes to one post happen one after another. */
  private async serialize(
    manager: EntityManager,
    postId: string,
    actorId: string,
  ): Promise<void> {
    await manager.query('SELECT pg_advisory_xact_lock(hashtext($1))', [
      `engagement:${postId}:${actorId}`,
    ]);
  }

  private weight(kind: EngagementKind): number {
    switch (kind) {
      case 'like':
        return this.config.get('ENGAGEMENT_POINTS_LIKE', { infer: true });
      case 'comment':
        return this.config.get('ENGAGEMENT_POINTS_COMMENT', { infer: true });
      case 'share':
        return this.config.get('ENGAGEMENT_POINTS_SHARE', { infer: true });
    }
  }

  /** Comments whose author is no longer an active account are left out. */
  private async toComments(comments: Comment[]): Promise<CommentResponseDto[]> {
    const authors = await this.users.summaries(
      comments.map((comment) => comment.authorId),
    );
    return comments.flatMap((comment) => {
      const author = authors.get(comment.authorId);
      return author
        ? [
            {
              id: comment.id,
              text: comment.body,
              createdAt: comment.createdAt.toISOString(),
              author,
            },
          ]
        : [];
    });
  }
}

/** Whether an `INSERT ... ON CONFLICT DO NOTHING ... RETURNING` wrote a row. */
function inserted(raw: unknown): boolean {
  return Array.isArray(raw) && raw.length > 0;
}

function commentNotFound() {
  return engagementError(404, 'comment_not_found', 'Comment not found');
}
