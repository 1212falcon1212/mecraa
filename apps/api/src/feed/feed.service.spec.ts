import type { HttpException } from '@nestjs/common';
import type { NetworkService } from '../network/network.service.js';
import type { PostsService } from '../posts/posts.service.js';
import type { UsersService } from '../users/users.service.js';
import { FeedService } from './feed.service.js';

describe('FeedService', () => {
  const findById = vi.fn();
  const connectedIds = vi.fn();
  const listFeed = vi.fn();
  const service = new FeedService(
    { findById } as unknown as UsersService,
    { connectedIds } as unknown as NetworkService,
    { listFeed } as unknown as PostsService,
  );

  beforeEach(() => {
    vi.resetAllMocks();
    listFeed.mockResolvedValue({ items: [], nextCursor: null });
  });

  it("reads Kent Duvarı from the viewer's own district", async () => {
    findById.mockResolvedValue({ id: 'u1', districtId: 7 });

    await service.city('u1', 10, 'abc');

    expect(listFeed).toHaveBeenCalledWith(
      { kind: 'district', districtId: 7 },
      'u1',
      10,
      'abc',
    );
  });

  it('has no Kent Duvarı for a user without a district', async () => {
    findById.mockResolvedValue({ id: 'u1', districtId: null });

    const error = await service
      .city('u1', 10, undefined)
      .catch((e: unknown) => e);

    expect(
      ((error as HttpException).getResponse() as { code: string }).code,
    ).toBe('district_required');
    expect(listFeed).not.toHaveBeenCalled();
  });

  it("fills the Network feed from the viewer's connections", async () => {
    connectedIds.mockResolvedValue(['u2', 'u3']);

    await service.connections('u1', 24, undefined);

    expect(listFeed).toHaveBeenCalledWith(
      { kind: 'authors', authorIds: ['u2', 'u3'] },
      'u1',
      24,
      undefined,
    );
  });
});
