import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { DataSource, Repository } from 'typeorm';
import { decodeCursor, encodeCursor } from '../common/cursor.js';
import { isUniqueViolation } from '../common/db-errors.js';
import type { UserSummaryDto } from '../users/dto/user-summary.dto.js';
import {
  notificationKey,
  NotificationsService,
} from '../notifications/notifications.service.js';
import { UsersService } from '../users/users.service.js';
import { Block } from './block.entity.js';
import { Connection } from './connection.entity.js';
import {
  CONNECTION_PAGE_DEFAULT,
  type ConnectionPageDto,
  type ConnectionStateDto,
  type IncomingRequestDto,
} from './dto/network.dto.js';
import { networkError } from './network.errors.js';

/** Most rows a list endpoint returns. */
const LIST_LIMIT = 200;

@Injectable()
export class NetworkService {
  constructor(
    @InjectRepository(Connection)
    private readonly connections: Repository<Connection>,
    @InjectRepository(Block) private readonly blocks: Repository<Block>,
    private readonly dataSource: DataSource,
    private readonly users: UsersService,
    private readonly notifications: NotificationsService,
  ) {}

  /**
   * Asks `targetId` to connect. A connection needs both sides: it exists
   * only once the other user accepts. If they have already asked, this
   * request is their answer and the two are connected.
   */
  async request(userId: string, targetId: string): Promise<ConnectionStateDto> {
    if (userId === targetId) {
      throw networkError(
        400,
        'connection_self',
        'You cannot connect to yourself',
      );
    }
    const people = await this.users.summaries([userId, targetId]);
    if (!people.has(targetId) || !people.has(userId)) {
      throw networkError(404, 'user_not_found', 'User not found');
    }

    if (await this.hasBlocked(targetId, userId)) {
      // Reported like an account that does not exist.
      throw networkError(404, 'user_not_found', 'User not found');
    }
    if (await this.hasBlocked(userId, targetId)) {
      throw networkError(409, 'user_blocked', 'You have blocked this user');
    }

    const existing = await this.between(userId, targetId);
    let asked = false;
    if (!existing) {
      try {
        await this.connections.insert({
          requesterId: userId,
          addresseeId: targetId,
        });
        asked = true;
      } catch (error) {
        // Both asked at the same moment; the other request won.
        if (!isUniqueViolation(error)) {
          throw error;
        }
        return this.request(userId, targetId);
      }
    } else if (
      existing.status === 'pending' &&
      existing.addresseeId === userId
    ) {
      await this.accept(userId, existing.id);
    }
    const state = await this.state(userId, targetId);
    if (asked && state.status === 'pending_sent' && state.requestId) {
      await this.notifications.add({
        recipientId: targetId,
        actorId: userId,
        type: 'connection_request',
        key: notificationKey.request(state.requestId),
        requestId: state.requestId,
      });
    }
    return state;
  }

  /** Accepts a request addressed to `userId`; both become connected. */
  async accept(userId: string, requestId: string): Promise<void> {
    const requesterId = await this.dataSource.transaction(async (manager) => {
      const result = await manager.update(
        Connection,
        { id: requestId, addresseeId: userId, status: 'pending' },
        { status: 'accepted', respondedAt: new Date() },
      );
      if (result.affected !== 1) {
        throw requestNotFound();
      }
      const row = await manager.findOneByOrFail(Connection, { id: requestId });
      await this.users.adjustNetworkCount(row.requesterId, 1, manager);
      await this.users.adjustNetworkCount(row.addresseeId, 1, manager);
      return row.requesterId;
    });
    // The request is answered; the one who asked hears about it instead.
    await this.notifications.remove(userId, notificationKey.request(requestId));
    await this.notifications.add({
      recipientId: requesterId,
      actorId: userId,
      type: 'connection_accepted',
      key: notificationKey.accepted(requestId),
      requestId,
    });
  }

  /** Declines a request sent to `userId`, or withdraws one they sent. */
  async removeRequest(userId: string, requestId: string): Promise<void> {
    const result = await this.connections
      .createQueryBuilder()
      .delete()
      .where('id = :requestId', { requestId })
      .andWhere("status = 'pending'")
      .andWhere('(requester_id = :userId OR addressee_id = :userId)', {
        userId,
      })
      .returning('addressee_id')
      .execute();
    const [removed] = result.raw as { addressee_id: string }[];
    if (!removed) {
      throw requestNotFound();
    }
    // The notification went with the request.
    await this.notifications.announce(removed.addressee_id);
  }

  /** Ends the connection between the two users. */
  async disconnect(userId: string, otherId: string): Promise<void> {
    await this.dataSource.transaction(async (manager) => {
      const result = await manager
        .createQueryBuilder()
        .delete()
        .from(Connection)
        .where("status = 'accepted'")
        .andWhere(PAIR, { a: userId, b: otherId })
        .execute();
      if (result.affected !== 1) {
        throw networkError(
          404,
          'connection_not_found',
          'You are not connected to this user',
        );
      }
      await this.users.adjustNetworkCount(userId, -1, manager);
      await this.users.adjustNetworkCount(otherId, -1, manager);
    });
  }

  async state(userId: string, otherId: string): Promise<ConnectionStateDto> {
    if (userId === otherId) {
      return { status: 'self', requestId: null };
    }
    // Only the blocker learns about a block; to the blocked user the other
    // simply is not there.
    if (await this.hasBlocked(userId, otherId)) {
      return { status: 'blocked', requestId: null };
    }
    const row = await this.between(userId, otherId);
    if (!row) {
      return { status: 'none', requestId: null };
    }
    if (row.status === 'accepted') {
      return { status: 'connected', requestId: null };
    }
    return {
      status: row.requesterId === userId ? 'pending_sent' : 'pending_received',
      requestId: row.id,
    };
  }

  /** Requests waiting for `userId`'s answer, newest first. */
  async incoming(userId: string): Promise<IncomingRequestDto[]> {
    const rows = await this.connections.find({
      where: { addresseeId: userId, status: 'pending' },
      order: { createdAt: 'DESC' },
      take: LIST_LIMIT,
    });
    const people = await this.users.summaries(
      rows.map((row) => row.requesterId),
    );
    return rows.flatMap((row) => {
      const user = people.get(row.requesterId);
      return user
        ? [{ id: row.id, user, createdAt: row.createdAt.toISOString() }]
        : [];
    });
  }

  /** The people `userId` is connected to, by username. */
  async list(userId: string): Promise<UserSummaryDto[]> {
    const ids = await this.connectedIds(userId);
    const people = await this.users.summaries(ids.slice(0, LIST_LIMIT));
    return [...people.values()].sort((a, b) =>
      a.username.localeCompare(b.username),
    );
  }

  /**
   * The connections of `ownerId`, as `viewerId` may see them: one's own
   * list, or the list of someone one is connected to. Nobody else is shown
   * who a person is connected to. People on either side of a block with
   * the viewer are left out.
   */
  async listOf(
    viewerId: string,
    ownerId: string,
    limit: number = CONNECTION_PAGE_DEFAULT,
    cursor?: string,
  ): Promise<ConnectionPageDto> {
    if (viewerId !== ownerId) {
      const owner = await this.users.summaries([ownerId]);
      if (!owner.has(ownerId) || (await this.hasBlocked(ownerId, viewerId))) {
        throw networkError(404, 'user_not_found', 'User not found');
      }
      if (!(await this.areConnected(viewerId, ownerId))) {
        throw networkError(
          403,
          'network_hidden',
          'Only their connections see who someone is connected to',
        );
      }
    }

    const builder = this.connections
      .createQueryBuilder('connection')
      .select('connection.id', 'id')
      .addSelect(SINCE, 'since')
      .addSelect(
        `CASE WHEN connection.requester_id = :ownerId
              THEN connection.addressee_id
              ELSE connection.requester_id END`,
        'other_id',
      )
      .where(
        `connection.status = 'accepted' AND
         (connection.requester_id = :ownerId OR
          connection.addressee_id = :ownerId)`,
        { ownerId },
      );
    if (cursor !== undefined) {
      const after = decodeCursor(cursor);
      if (!after) {
        throw networkError(
          400,
          'network_input_invalid',
          'The cursor is not valid',
        );
      }
      builder.andWhere(`(${SINCE}, connection.id) < (:createdAt, :id)`, after);
    }
    const hidden = await this.hiddenIds(viewerId);
    if (hidden.length > 0) {
      builder.andWhere(
        `connection.requester_id NOT IN (:...hidden) AND
         connection.addressee_id NOT IN (:...hidden)`,
        { hidden },
      );
    }
    const rows = await builder
      .orderBy(SINCE, 'DESC')
      .addOrderBy('connection.id', 'DESC')
      .limit(limit + 1)
      .getRawMany<{ id: string; since: Date; other_id: string }>();

    const page = rows.slice(0, limit);
    const last = page.at(-1);
    const people = await this.users.summaries(page.map((row) => row.other_id));
    return {
      // Suspended accounts are absent from the summaries.
      items: page.flatMap((row) => people.get(row.other_id) ?? []),
      nextCursor:
        rows.length > limit && last
          ? encodeCursor({ createdAt: last.since, id: last.id })
          : null,
    };
  }

  /** Ids of everyone `userId` has an accepted connection with. */
  async connectedIds(userId: string): Promise<string[]> {
    const rows = await this.connections.find({
      where: [
        { requesterId: userId, status: 'accepted' },
        { addresseeId: userId, status: 'accepted' },
      ],
    });
    return rows.map((row) =>
      row.requesterId === userId ? row.addresseeId : row.requesterId,
    );
  }

  async areConnected(a: string, b: string): Promise<boolean> {
    return (await this.between(a, b))?.status === 'accepted';
  }

  /**
   * Blocks `targetId`. Whatever connected the two, a connection or an open
   * request, ends with it. Blocking someone twice changes nothing.
   */
  async block(userId: string, targetId: string): Promise<void> {
    if (userId === targetId) {
      throw networkError(400, 'block_self', 'You cannot block yourself');
    }
    const people = await this.users.summaries([targetId]);
    // Someone who blocked the caller is as good as gone for them, but may
    // still be blocked back.
    if (!people.has(targetId)) {
      throw networkError(404, 'user_not_found', 'User not found');
    }
    await this.dataSource.transaction(async (manager) => {
      await manager
        .createQueryBuilder()
        .insert()
        .into(Block)
        .values({ blockerId: userId, blockedId: targetId })
        .orIgnore()
        .execute();
      const removed = await manager
        .createQueryBuilder()
        .delete()
        .from(Connection)
        .where(PAIR, { a: userId, b: targetId })
        .returning('status')
        .execute();
      const rows = removed.raw as { status: string }[];
      if (rows.some((row) => row.status === 'accepted')) {
        await this.users.adjustNetworkCount(userId, -1, manager);
        await this.users.adjustNetworkCount(targetId, -1, manager);
      }
    });
    await this.notifications.forgetBetween(userId, targetId);
  }

  /** Lifts the caller's block. The old connection does not come back. */
  async unblock(userId: string, targetId: string): Promise<void> {
    const result = await this.blocks.delete({
      blockerId: userId,
      blockedId: targetId,
    });
    if (result.affected !== 1) {
      throw networkError(404, 'block_not_found', 'You have not blocked them');
    }
  }

  /** The people `userId` has blocked, newest first. */
  async blocked(userId: string): Promise<UserSummaryDto[]> {
    const rows = await this.blocks.find({
      where: { blockerId: userId },
      order: { createdAt: 'DESC' },
      take: LIST_LIMIT,
    });
    const people = await this.users.summaries(rows.map((row) => row.blockedId));
    return rows.flatMap((row) => people.get(row.blockedId) ?? []);
  }

  hasBlocked(blockerId: string, blockedId: string): Promise<boolean> {
    return this.blocks.existsBy({ blockerId, blockedId });
  }

  /** True when either of the two has blocked the other. */
  async isBlockedBetween(a: string, b: string): Promise<boolean> {
    return (
      a !== b &&
      ((await this.hasBlocked(a, b)) || (await this.hasBlocked(b, a)))
    );
  }

  /**
   * Everyone whose content `userId` must not see: the people they blocked
   * and the people who blocked them.
   */
  async hiddenIds(userId: string): Promise<string[]> {
    const rows = await this.blocks.find({
      where: [{ blockerId: userId }, { blockedId: userId }],
    });
    return rows.map((row) =>
      row.blockerId === userId ? row.blockedId : row.blockerId,
    );
  }

  private between(a: string, b: string): Promise<Connection | null> {
    return this.connections
      .createQueryBuilder('connection')
      .where(PAIR, { a, b })
      .getOne();
  }
}

/** When a connection began: when the request was accepted. */
const SINCE = 'COALESCE(connection.responded_at, connection.created_at)';

const PAIR =
  '((requester_id = :a AND addressee_id = :b) OR ' +
  '(requester_id = :b AND addressee_id = :a))';

function requestNotFound() {
  return networkError(404, 'request_not_found', 'Request not found');
}
