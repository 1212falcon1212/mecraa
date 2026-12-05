import type { HttpException } from '@nestjs/common';
import type { ConfigService } from '@nestjs/config';
import type { DataSource, EntityManager, Repository } from 'typeorm';
import type { EnvironmentVariables } from '../config/env.validation.js';
import type { NetworkService } from '../network/network.service.js';
import type { NotificationsService } from '../notifications/notifications.service.js';
import type { UsersService } from '../users/users.service.js';
import { EngagementService } from './engagement.service.js';
import type {
  Comment,
  EngagementEvent,
  Like,
  Share,
} from './entities/engagement.entities.js';

/**
 * The scoring rules, with the database replaced by a list of events. The
 * same rules run against PostgreSQL in test/social.e2e-spec.ts.
 */
describe('EngagementService scoring', () => {
  const post = { id: 'post-1', authorId: 'author' };
  let events: { actorId: string; kind: string; points: number }[];
  let likes: Set<string>;
  const adjustEngagementScore = vi.fn();
  const connectedIds = vi.fn();
  const weights: Record<string, number> = {
    ENGAGEMENT_POINTS_LIKE: 2,
    ENGAGEMENT_POINTS_COMMENT: 7,
    ENGAGEMENT_POINTS_SHARE: 11,
  };

  const insertBuilder = {
    insert: () => insertBuilder,
    into: () => insertBuilder,
    orIgnore: () => insertBuilder,
    values(row: { userId: string }) {
      insertBuilder.row = row;
      return insertBuilder;
    },
    row: { userId: '' },
    execute() {
      const fresh = !likes.has(insertBuilder.row.userId);
      likes.add(insertBuilder.row.userId);
      return Promise.resolve({ raw: fresh ? [{}] : [] });
    },
  };
  const manager = {
    query(sql: string, params: string[]) {
      if (!sql.includes('SUM(points)')) {
        return Promise.resolve([]);
      }
      const [, actorId, kind] = params;
      const held = events
        .filter((event) => event.actorId === actorId && event.kind === kind)
        .reduce((sum, event) => sum + event.points, 0);
      return Promise.resolve([{ held: String(held) }]);
    },
    createQueryBuilder: () => insertBuilder,
    delete(_: unknown, where: { userId: string }) {
      return Promise.resolve({ affected: likes.delete(where.userId) ? 1 : 0 });
    },
    insert(_: unknown, event: (typeof events)[number]) {
      events.push(event);
      return Promise.resolve();
    },
  } as unknown as EntityManager;

  const service = new EngagementService(
    {} as Repository<Like>,
    {} as Repository<Comment>,
    {} as Repository<Share>,
    {} as Repository<EngagementEvent>,
    {
      transaction: (work: (m: EntityManager) => Promise<unknown>) =>
        work(manager),
    } as unknown as DataSource,
    { adjustEngagementScore } as unknown as UsersService,
    { connectedIds } as unknown as NetworkService,
    {
      get: (key: string) => weights[key],
    } as unknown as ConfigService<EnvironmentVariables, true>,
    {
      add: () => Promise.resolve(),
      retract: () => Promise.resolve(),
      announce: () => Promise.resolve(),
    } as unknown as NotificationsService,
  );

  beforeEach(() => {
    vi.resetAllMocks();
    events = [];
    likes = new Set();
  });

  const moves = () =>
    adjustEngagementScore.mock.calls.map(
      ([userId, delta]: [string, number]) => [userId, delta],
    );

  it('takes the points for a like from configuration', async () => {
    await service.like(post, 'fan');

    expect(moves()).toEqual([['author', 2]]);
  });

  it('counts a like once however often it is sent', async () => {
    await service.like(post, 'fan');
    await service.like(post, 'fan');

    expect(moves()).toEqual([['author', 2]]);
    expect(events).toHaveLength(1);
  });

  it('gives back exactly what the like earned', async () => {
    await service.like(post, 'fan');
    weights.ENGAGEMENT_POINTS_LIKE = 5;
    await service.unlike(post, 'fan');
    weights.ENGAGEMENT_POINTS_LIKE = 2;

    expect(moves()).toEqual([
      ['author', 2],
      ['author', -2],
    ]);
  });

  it('does nothing when there is no like to take back', async () => {
    await service.unlike(post, 'fan');

    expect(events).toEqual([]);
    expect(moves()).toEqual([]);
  });

  it('records but does not score a like on one’s own post', async () => {
    await service.like(post, 'author');
    await service.unlike(post, 'author');

    expect(events.map((event) => event.points)).toEqual([0, 0]);
    expect(moves()).toEqual([]);
  });

  it('shares only with connections', async () => {
    connectedIds.mockResolvedValue(['friend']);

    const error = await service
      .share(post, 'fan', ['friend', 'stranger'])
      .catch((e: unknown) => e);

    expect(
      ((error as HttpException).getResponse() as { code: string }).code,
    ).toBe('share_recipient_invalid');
    expect(events).toEqual([]);
  });
});
