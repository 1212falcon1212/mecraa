import { HttpException, Injectable, Logger } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { DataSource, In, IsNull, Repository } from 'typeorm';
import { decodeCursor, encodeCursor } from '../common/cursor.js';
import { RealtimeHub } from '../realtime/realtime.hub.js';
import { UsersService } from '../users/users.service.js';
import { PushService } from './push.service.js';
import type {
  NotificationEvent,
  NotificationPageDto,
  NotificationResponseDto,
} from './dto/notifications.dto.js';
import {
  Notification,
  NotificationActor,
  type NotificationType,
} from './notification.entities.js';

/** How many of the people behind a line are named in it. */
const NAMED_ACTORS = 2;
const PREVIEW_LENGTH = 140;
/** A line that keeps growing pushes again only after this long. */
const REPEAT_PUSH_AFTER_MS = 60 * 60 * 1000;

/** What a notification is about; one line exists per recipient and key. */
export const notificationKey = {
  like: (postId: string) => `like:${postId}`,
  comment: (commentId: string) => `comment:${commentId}`,
  share: (postId: string, actorId: string) => `share:${postId}:${actorId}`,
  request: (requestId: string) => `request:${requestId}`,
  accepted: (requestId: string) => `accepted:${requestId}`,
};

export interface NotificationInput {
  recipientId: string;
  actorId: string;
  type: NotificationType;
  key: string;
  postId?: string;
  commentId?: string;
  requestId?: string;
  preview?: string;
}

/**
 * The notification centre. Other modules report what happened through
 * `add` and take it back through `retract`; nothing here decides whether
 * the actor was allowed to do it. A line about a post, a comment or a
 * request disappears with that row.
 *
 * Reporting never fails the action it reports: a notification that could
 * not be written is logged and dropped.
 */
@Injectable()
export class NotificationsService {
  private readonly logger = new Logger(NotificationsService.name);

  constructor(
    @InjectRepository(Notification)
    private readonly notifications: Repository<Notification>,
    @InjectRepository(NotificationActor)
    private readonly actors: Repository<NotificationActor>,
    private readonly dataSource: DataSource,
    private readonly users: UsersService,
    private readonly hub: RealtimeHub,
    private readonly pushes: PushService,
  ) {}

  /**
   * Tells the recipient that the actor did something. Someone joining an
   * existing line moves it to the top and makes it unread again. People are
   * not told about what they did themselves.
   */
  async add(input: NotificationInput): Promise<void> {
    if (input.recipientId === input.actorId) {
      return;
    }
    try {
      const changed = await this.dataSource.transaction(async (manager) => {
        const rows: { id: string; created: boolean }[] = await manager.query(
          `INSERT INTO notifications
             (user_id, type, group_key, post_id, comment_id, request_id, preview)
           VALUES ($1, $2, $3, $4, $5, $6, $7)
           ON CONFLICT (user_id, group_key)
             DO UPDATE SET group_key = EXCLUDED.group_key
           RETURNING id, (xmax = 0) AS created`,
          [
            input.recipientId,
            input.type,
            input.key,
            input.postId ?? null,
            input.commentId ?? null,
            input.requestId ?? null,
            input.preview?.slice(0, PREVIEW_LENGTH) ?? null,
          ],
        );
        const line = rows[0];
        if (!line) {
          return null;
        }
        const joined = await manager
          .createQueryBuilder()
          .insert()
          .into(NotificationActor)
          .values({ notificationId: line.id, actorId: input.actorId })
          .orIgnore()
          .returning('actor_id')
          .execute();
        if (!Array.isArray(joined.raw) || joined.raw.length === 0) {
          return null;
        }
        if (!line.created) {
          await manager.query(
            `UPDATE notifications SET updated_at = now(), read_at = NULL
              WHERE id = $1`,
            [line.id],
          );
        }
        return line.id;
      });
      if (changed) {
        await this.announce(input.recipientId);
        await this.push(changed, input);
      }
    } catch (error) {
      this.logger.warn(
        `Notification ${input.key} not written: ${String(error)}`,
      );
    }
  }

  /**
   * Pushes the line to the recipient's phone. A line others keep joining
   * (likes on a post) pushes for the first of them and then at most once
   * in a while.
   */
  private async push(id: string, input: NotificationInput): Promise<void> {
    const line = await this.notifications.findOneBy({ id });
    if (
      !line ||
      (line.pushedAt &&
        Date.now() - line.pushedAt.getTime() < REPEAT_PUSH_AFTER_MS)
    ) {
      return;
    }
    const others = (await this.actors.countBy({ notificationId: id })) - 1;
    const sent = await this.pushes.push({
      recipientId: input.recipientId,
      actorId: input.actorId,
      kind: input.type,
      others: Math.max(others, 0),
      preview: line.preview,
      postId: line.postId,
    });
    if (sent) {
      await this.notifications.update({ id }, { pushedAt: new Date() });
    }
  }

  /**
   * Takes the actor out of a line. The line goes when nobody is left in it.
   */
  async retract(
    recipientId: string,
    key: string,
    actorId: string,
  ): Promise<void> {
    try {
      const line = await this.notifications.findOneBy({
        userId: recipientId,
        groupKey: key,
      });
      if (!line) {
        return;
      }
      await this.actors.delete({ notificationId: line.id, actorId });
      await this.dropEmpty([line.id]);
      await this.announce(recipientId);
    } catch (error) {
      this.logger.warn(`Notification ${key} not retracted: ${String(error)}`);
    }
  }

  /** Removes a whole line, whoever is in it. */
  async remove(recipientId: string, key: string): Promise<void> {
    try {
      const result = await this.notifications.delete({
        userId: recipientId,
        groupKey: key,
      });
      if (result.affected) {
        await this.announce(recipientId);
      }
    } catch (error) {
      this.logger.warn(`Notification ${key} not removed: ${String(error)}`);
    }
  }

  /** Removes everything the two users were told about each other. */
  async forgetBetween(a: string, b: string): Promise<void> {
    const removed: { notification_id: string }[] = await this.dataSource.query(
      `DELETE FROM notification_actors actor USING notifications line
        WHERE line.id = actor.notification_id
          AND ((line.user_id = $1 AND actor.actor_id = $2)
            OR (line.user_id = $2 AND actor.actor_id = $1))
        RETURNING actor.notification_id`,
      [a, b],
    );
    await this.dropEmpty(removed.map((row) => row.notification_id));
    await this.announce(a);
    await this.announce(b);
  }

  /** The caller's notifications, most recently changed first. */
  async list(
    userId: string,
    limit: number,
    cursor: string | undefined,
  ): Promise<NotificationPageDto> {
    const builder = this.notifications
      .createQueryBuilder('line')
      .where('line.user_id = :userId', { userId });
    if (cursor !== undefined) {
      const before = decodeCursor(cursor);
      if (!before) {
        throw new HttpException(
          {
            statusCode: 400,
            code: 'notification_input_invalid',
            message: 'The cursor is not valid',
          },
          400,
        );
      }
      builder.andWhere(
        '(line.updated_at, line.id) < (:createdAt, :id)',
        before,
      );
    }
    const rows = await builder
      .orderBy('line.updated_at', 'DESC')
      .addOrderBy('line.id', 'DESC')
      .limit(limit + 1)
      .getMany();
    const page = rows.slice(0, limit);
    const last = page.at(-1);
    return {
      items: await this.toResponses(page),
      nextCursor:
        rows.length > limit && last
          ? encodeCursor({ createdAt: last.updatedAt, id: last.id })
          : null,
    };
  }

  unreadCount(userId: string): Promise<number> {
    return this.notifications.countBy({ userId, readAt: IsNull() });
  }

  /** Marks everything the caller has as read. */
  async markRead(userId: string): Promise<void> {
    const result = await this.notifications.update(
      { userId, readAt: IsNull() },
      { readAt: new Date() },
    );
    if (result.affected) {
      await this.announce(userId);
    }
  }

  /** Lines whose actors are all gone say nothing and are left out. */
  private async toResponses(
    lines: Notification[],
  ): Promise<NotificationResponseDto[]> {
    if (lines.length === 0) {
      return [];
    }
    const actors = await this.actors.find({
      where: { notificationId: In(lines.map((line) => line.id)) },
      order: { createdAt: 'DESC' },
    });
    const byLine = new Map<string, string[]>();
    for (const actor of actors) {
      const ids = byLine.get(actor.notificationId) ?? [];
      ids.push(actor.actorId);
      byLine.set(actor.notificationId, ids);
    }
    const people = await this.users.summaries([
      ...new Set(actors.map((actor) => actor.actorId)),
    ]);
    return lines.flatMap((line) => {
      const known = (byLine.get(line.id) ?? []).flatMap(
        (id) => people.get(id) ?? [],
      );
      if (known.length === 0) {
        return [];
      }
      return [
        {
          id: line.id,
          type: line.type,
          actors: known.slice(0, NAMED_ACTORS),
          actorCount: known.length,
          postId: line.postId,
          commentId: line.commentId,
          requestId: line.requestId,
          preview: line.preview,
          read: line.readAt !== null,
          createdAt: line.updatedAt.toISOString(),
        },
      ];
    });
  }

  private async dropEmpty(ids: string[]): Promise<void> {
    if (ids.length === 0) {
      return;
    }
    await this.dataSource.query(
      `DELETE FROM notifications line
        WHERE line.id = ANY($1)
          AND NOT EXISTS (SELECT 1 FROM notification_actors actor
                           WHERE actor.notification_id = line.id)`,
      [ids],
    );
  }

  /** Sends the user's devices their unread count. */
  async announce(userId: string): Promise<void> {
    if (!this.hub.isOnline(userId)) {
      return;
    }
    this.hub.emit(userId, {
      type: 'notification',
      unreadCount: await this.unreadCount(userId),
    } satisfies NotificationEvent);
  }
}
