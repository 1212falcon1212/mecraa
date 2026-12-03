import { UnauthorizedException } from '@nestjs/common';
import type { District } from '../geo/district.entity.js';
import { UsersController } from './users.controller.js';
import type { UsersService } from './users.service.js';

describe('UsersController', () => {
  const findById = vi.fn();
  const toResponse = vi.fn();
  const setDistrict = vi.fn();
  const controller = new UsersController({
    findById,
    toResponse,
    setDistrict,
  } as unknown as UsersService);
  const auth = { userId: 'user-1', deviceId: 'device-1' };

  beforeEach(() => vi.resetAllMocks());

  it('returns the signed-in user', async () => {
    const user = { id: 'user-1' };
    const response = { id: 'user-1', phone: '+905321234567' };
    findById.mockResolvedValue(user);
    toResponse.mockResolvedValue(response);

    await expect(controller.me(auth)).resolves.toBe(response);
    expect(findById).toHaveBeenCalledWith('user-1');
    expect(toResponse).toHaveBeenCalledWith(user);
  });

  it('responds 401 when the account no longer exists', async () => {
    findById.mockResolvedValue(null);

    await expect(controller.me(auth)).rejects.toBeInstanceOf(
      UnauthorizedException,
    );
  });

  it('sets the district for the signed-in user only', async () => {
    const district: District = {
      id: 7,
      name: 'Kadıköy',
      provinceCode: 34,
      provinceName: 'İstanbul',
    };
    setDistrict.mockResolvedValue(district);
    const dto = { latitude: 40.99, longitude: 29.03 };

    await expect(controller.setDistrict(auth, dto)).resolves.toEqual({
      id: 7,
      name: 'Kadıköy',
      provinceCode: 34,
      provinceName: 'İstanbul',
    });
    expect(setDistrict).toHaveBeenCalledWith('user-1', dto);
  });
});
