import { HttpException } from '@nestjs/common';
import type { Repository } from 'typeorm';
import type { District } from '../geo/district.entity.js';
import type { GeoService } from '../geo/geo.service.js';
import type { User } from './user.entity.js';
import { UsersService } from './users.service.js';

const kadikoy: District = {
  id: 7,
  name: 'Kadıköy',
  provinceCode: 34,
  provinceName: 'İstanbul',
};

describe('UsersService.setDistrict', () => {
  const update = vi.fn();
  const resolve = vi.fn();
  const findDistrictById = vi.fn();
  const service = new UsersService(
    { update } as unknown as Repository<User>,
    { resolve, findDistrictById } as unknown as GeoService,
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
