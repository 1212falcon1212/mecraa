import { HttpException } from '@nestjs/common';
import { QueryFailedError, type Repository } from 'typeorm';
import type { District } from '../geo/district.entity.js';
import type { GeoService } from '../geo/geo.service.js';
import type { MediaAsset } from '../media/media-asset.entity.js';
import type { SearchIndexService } from '../search/search-index.service.js';
import type { MediaService } from '../media/media.service.js';
import type { User } from './user.entity.js';
import { UsersService } from './users.service.js';

const kadikoy: District = {
  id: 7,
  name: 'Kadıköy',
  provinceCode: 34,
  provinceName: 'İstanbul',
};

/** A media module in which nobody has a profile photo. */
const noMedia = {
  findByIds: () => Promise.resolve(new Map<string, MediaAsset>()),
} as unknown as MediaService;

const noSearch = {
  upsert: () => Promise.resolve(),
  remove: () => Promise.resolve(),
} as unknown as SearchIndexService;

describe('UsersService.setDistrict', () => {
  const update = vi.fn();
  const resolve = vi.fn();
  const findDistrictById = vi.fn();
  // The account as it is read back for the search index.
  const findOneByOrFail = () =>
    Promise.resolve({ id: 'user-1', status: 'active', username: null });
  const service = new UsersService(
    { update, findOneByOrFail } as unknown as Repository<User>,
    { resolve, findDistrictById } as unknown as GeoService,
    noMedia,
    noSearch,
  );

  beforeEach(() => vi.resetAllMocks());

  async function errorCode(promise: Promise<unknown>): Promise<unknown> {
    const error = await promise.catch((e: unknown) => e);
    expect(error).toBeInstanceOf(HttpException);
    return ((error as HttpException).getResponse() as { code: string }).code;
  }

  it('stores the district of a position, never the position', async () => {
    resolve.mockResolvedValue(kadikoy);

    await expect(
      service.setDistrict('user-1', { latitude: 40.99, longitude: 29.03 }),
    ).resolves.toBe(kadikoy);

    expect(resolve).toHaveBeenCalledWith(40.99, 29.03);
    expect(update).toHaveBeenCalledTimes(1);
    const [criteria, changes] = update.mock.calls[0] as [
      unknown,
      Record<string, unknown>,
    ];
    expect(criteria).toEqual({ id: 'user-1' });
    expect(Object.keys(changes).sort()).toEqual([
      'districtId',
      'districtSource',
      'districtUpdatedAt',
    ]);
    expect(changes.districtId).toBe(7);
    expect(changes.districtSource).toBe('gps');
  });

  it('marks a district picked by hand as manual', async () => {
    findDistrictById.mockResolvedValue(kadikoy);

    await service.setDistrict('user-1', { districtId: 7 });

    expect(resolve).not.toHaveBeenCalled();
    expect(update).toHaveBeenCalledWith(
      { id: 'user-1' },
      expect.objectContaining({ districtId: 7, districtSource: 'manual' }),
    );
  });

  it('rejects a position outside every district', async () => {
    resolve.mockResolvedValue(null);

    expect(
      await errorCode(
        service.setDistrict('user-1', { latitude: 48.85, longitude: 2.35 }),
      ),
    ).toBe('location_unsupported');
    expect(update).not.toHaveBeenCalled();
  });

  it('rejects an unknown district id', async () => {
    findDistrictById.mockResolvedValue(null);

    expect(
      await errorCode(service.setDistrict('user-1', { districtId: 9 })),
    ).toBe('district_not_found');
    expect(update).not.toHaveBeenCalled();
  });

  it.each([
    ['nothing', {}],
    ['latitude only', { latitude: 41 }],
    ['longitude only', { longitude: 29 }],
    ['position and district', { latitude: 41, longitude: 29, districtId: 7 }],
  ])('rejects %s', async (_label, dto) => {
    expect(await errorCode(service.setDistrict('user-1', dto))).toBe(
      'district_input_invalid',
    );
    expect(update).not.toHaveBeenCalled();
  });
});

describe('UsersService profile', () => {
  const update = vi.fn();
  const findOneBy = vi.fn();
  const findOneByOrFail = vi.fn();
  const service = new UsersService(
    { update, findOneBy, findOneByOrFail } as unknown as Repository<User>,
    {} as GeoService,
    noMedia,
    noSearch,
  );

  beforeEach(() => vi.resetAllMocks());

  async function errorBody(promise: Promise<unknown>) {
    const error = await promise.catch((e: unknown) => e);
    expect(error).toBeInstanceOf(HttpException);
    const http = error as HttpException;
    return {
      status: http.getStatus(),
      code: (http.getResponse() as { code: string }).code,
    };
  }

  it('changes only the fields that were sent', async () => {
    findOneByOrFail.mockResolvedValue({ id: 'user-1', username: null });
    await service.updateProfile('user-1', { displayName: 'Kerem Deniz' });

    expect(update).toHaveBeenCalledWith(
      { id: 'user-1' },
      { displayName: 'Kerem Deniz' },
    );
  });

  it('clears the bio when it is sent empty', async () => {
    await service.updateProfile('user-1', { bio: '' });

    expect(update).toHaveBeenCalledWith({ id: 'user-1' }, { bio: null });
  });

  it('does not touch the database when nothing was sent', async () => {
    await service.updateProfile('user-1', {});

    expect(update).not.toHaveBeenCalled();
    expect(findOneByOrFail).toHaveBeenCalledWith({ id: 'user-1' });
  });

  it('rejects a reserved username', async () => {
    expect(
      await errorBody(service.updateProfile('user-1', { username: 'mecraa' })),
    ).toEqual({ status: 400, code: 'username_reserved' });
    expect(update).not.toHaveBeenCalled();
  });

  it('reports a username another user holds as taken', async () => {
    update.mockRejectedValue(
      new QueryFailedError(
        'UPDATE',
        [],
        Object.assign(new Error(), { code: '23505' }),
      ),
    );

    expect(
      await errorBody(service.updateProfile('user-1', { username: 'kerem' })),
    ).toEqual({ status: 409, code: 'username_taken' });
  });

  describe('checkUsername', () => {
    it('is available when nobody holds it', async () => {
      findOneBy.mockResolvedValue(null);

      await expect(service.checkUsername('user-1', 'kerem')).resolves.toEqual({
        username: 'kerem',
        available: true,
      });
    });

    it('is available to the user who already holds it', async () => {
      findOneBy.mockResolvedValue({ id: 'user-1' });

      expect((await service.checkUsername('user-1', 'kerem')).available).toBe(
        true,
      );
    });

    it.each([
      ['invalid', 'ab', null],
      ['reserved', 'admin', null],
      ['taken', 'kerem', { id: 'user-2' }],
    ])('reports %s', async (reason, username, owner) => {
      findOneBy.mockResolvedValue(owner);

      await expect(service.checkUsername('user-1', username)).resolves.toEqual({
        username,
        available: false,
        reason,
      });
    });
  });
});

describe('UsersService.findPublicProfile', () => {
  const findOneBy = vi.fn();
  const findDistrictById = vi.fn();
  const service = new UsersService(
    { findOneBy } as unknown as Repository<User>,
    { findDistrictById } as unknown as GeoService,
    noMedia,
    noSearch,
  );

  const defne = (districtId: number | null) =>
    ({
      id: 'user-2',
      phone: '+905321112233',
      accountType: 'individual',
      status: 'active',
      username: 'defne.kaya',
      displayName: 'Defne Kaya',
      bio: null,
      avatarMediaId: null,
      districtId,
      postCount: 3,
      networkCount: 4,
      engagementScore: 17,
    }) as User;

  beforeEach(() => vi.resetAllMocks());

  async function errorCode(promise: Promise<unknown>): Promise<unknown> {
    const error = await promise.catch((e: unknown) => e);
    expect(error).toBeInstanceOf(HttpException);
    expect((error as HttpException).getStatus()).toBe(404);
    return ((error as HttpException).getResponse() as { code: string }).code;
  }

  it('returns only the public fields', async () => {
    findOneBy.mockResolvedValue(defne(7));
    findDistrictById.mockResolvedValue(kadikoy);

    const profile = await service.findPublicProfile('defne.kaya');

    expect(profile).toEqual({
      id: 'user-2',
      username: 'defne.kaya',
      displayName: 'Defne Kaya',
      bio: null,
      avatarUrl: null,
      district: kadikoy,
      stats: { engagementScore: 17, postCount: 3, networkCount: 4 },
    });
  });

  it('looks the name up in lower case among active accounts', async () => {
    findOneBy.mockResolvedValue(defne(null));

    const profile = await service.findPublicProfile(' Defne.Kaya ');

    expect(findOneBy).toHaveBeenCalledWith({
      username: 'defne.kaya',
      status: 'active',
    });
    expect(profile.district).toBeNull();
    expect(findDistrictById).not.toHaveBeenCalled();
  });

  it('reports an unknown or suspended user as not found', async () => {
    findOneBy.mockResolvedValue(null);

    expect(await errorCode(service.findPublicProfile('nobody'))).toBe(
      'user_not_found',
    );
  });

  it('does not query for a name that cannot exist', async () => {
    expect(await errorCode(service.findPublicProfile('şahin!'))).toBe(
      'user_not_found',
    );
    expect(findOneBy).not.toHaveBeenCalled();
  });
});

describe('UsersService profile photo', () => {
  const update = vi.fn();
  const findOneByOrFail = vi.fn();
  const uploadAvatar = vi.fn();
  const remove = vi.fn();
  const service = new UsersService(
    { update, findOneByOrFail } as unknown as Repository<User>,
    {} as GeoService,
    { uploadAvatar, remove } as unknown as MediaService,
  );
  const file = Buffer.from('photo');

  beforeEach(() => vi.resetAllMocks());

  it('sets the uploaded photo and deletes the one it replaces', async () => {
    uploadAvatar.mockResolvedValue({ id: 'new-asset' });
    findOneByOrFail.mockResolvedValue({ id: 'user-1', avatarMediaId: 'old' });

    await service.setAvatar('user-1', file);

    expect(uploadAvatar).toHaveBeenCalledWith('user-1', file);
    expect(update).toHaveBeenCalledWith(
      { id: 'user-1' },
      { avatarMediaId: 'new-asset' },
    );
    expect(remove).toHaveBeenCalledExactlyOnceWith('old');
  });

  it('deletes nothing when there was no photo before', async () => {
    uploadAvatar.mockResolvedValue({ id: 'new-asset' });
    findOneByOrFail.mockResolvedValue({ id: 'user-1', avatarMediaId: null });

    await service.setAvatar('user-1', file);

    expect(remove).not.toHaveBeenCalled();
  });

  it('keeps the current photo when the upload is rejected', async () => {
    uploadAvatar.mockRejectedValue(new HttpException('unsupported', 415));

    await expect(service.setAvatar('user-1', file)).rejects.toThrow(
      HttpException,
    );
    expect(update).not.toHaveBeenCalled();
    expect(remove).not.toHaveBeenCalled();
  });

  it('removes the photo and its stored file', async () => {
    findOneByOrFail.mockResolvedValue({ id: 'user-1', avatarMediaId: 'old' });

    const user = await service.removeAvatar('user-1');

    expect(update).toHaveBeenCalledWith(
      { id: 'user-1' },
      { avatarMediaId: null },
    );
    expect(remove).toHaveBeenCalledExactlyOnceWith('old');
    expect(user.avatarMediaId).toBeNull();
  });

  it('does nothing when there is no photo to remove', async () => {
    findOneByOrFail.mockResolvedValue({ id: 'user-1', avatarMediaId: null });

    await service.removeAvatar('user-1');

    expect(update).not.toHaveBeenCalled();
    expect(remove).not.toHaveBeenCalled();
  });
});
