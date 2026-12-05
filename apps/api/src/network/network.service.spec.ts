import type { HttpException } from '@nestjs/common';
import type { DataSource, Repository } from 'typeorm';
import type { NotificationsService } from '../notifications/notifications.service.js';
import type { UsersService } from '../users/users.service.js';
import type { Block } from './block.entity.js';
import type { Connection } from './connection.entity.js';
import { NetworkService } from './network.service.js';

const code = (error: unknown) =>
  ((error as HttpException).getResponse() as { code: string }).code;

describe('NetworkService', () => {
  const getOne = vi.fn();
  const insert = vi.fn();
  const find = vi.fn();
  const summaries = vi.fn();
  const addNotification = vi.fn();
  const builder = { where: () => builder, getOne };
  const service = new NetworkService(
    {
      insert,
      find,
      createQueryBuilder: () => builder,
    } as unknown as Repository<Connection>,
    { existsBy: () => Promise.resolve(false) } as unknown as Repository<Block>,
    {} as DataSource,
    { summaries } as unknown as UsersService,
    { add: addNotification } as unknown as NotificationsService,
  );
  const person = (id: string) => [id, { id, username: id }] as const;

  beforeEach(() => vi.resetAllMocks());

  it('does not let a user connect to themselves', async () => {
    const error = await service.request('a', 'a').catch((e: unknown) => e);

    expect(code(error)).toBe('connection_self');
    expect(insert).not.toHaveBeenCalled();
  });

  it('reports users without an active profile as not found', async () => {
    summaries.mockResolvedValue(new Map([person('a')]));

    const error = await service.request('a', 'b').catch((e: unknown) => e);

    expect(code(error)).toBe('user_not_found');
  });

  it('starts as a request, not as a connection', async () => {
    summaries.mockResolvedValue(new Map([person('a'), person('b')]));
    getOne.mockResolvedValueOnce(null).mockResolvedValueOnce({
      id: 'r1',
      requesterId: 'a',
      addresseeId: 'b',
      status: 'pending',
    });

    const state = await service.request('a', 'b');

    expect(insert).toHaveBeenCalledWith({ requesterId: 'a', addresseeId: 'b' });
    expect(state).toEqual({ status: 'pending_sent', requestId: 'r1' });
    expect(addNotification).toHaveBeenCalledWith(
      expect.objectContaining({
        recipientId: 'b',
        actorId: 'a',
        type: 'connection_request',
      }),
    );
  });

  it('tells each side of a request apart', async () => {
    getOne.mockResolvedValue({
      id: 'r1',
      requesterId: 'a',
      addresseeId: 'b',
      status: 'pending',
    });

    expect(await service.state('b', 'a')).toEqual({
      status: 'pending_received',
      requestId: 'r1',
    });
    expect(await service.areConnected('a', 'b')).toBe(false);
  });

  it('lists the other side of each accepted connection', async () => {
    find.mockResolvedValue([
      { requesterId: 'a', addresseeId: 'b' },
      { requesterId: 'c', addresseeId: 'a' },
    ]);

    expect(await service.connectedIds('a')).toEqual(['b', 'c']);
  });
});
