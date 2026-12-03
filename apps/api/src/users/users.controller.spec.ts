import { UnauthorizedException } from '@nestjs/common';
import type { User } from './user.entity.js';
import { UsersController } from './users.controller.js';
import type { UsersService } from './users.service.js';

describe('UsersController', () => {
  const findById = vi.fn();
  const controller = new UsersController({
    findById,
  } as unknown as UsersService);
  const auth = { userId: 'user-1', deviceId: 'device-1' };

  beforeEach(() => findById.mockReset());

  it('returns only the public fields of the signed-in user', async () => {
    const user: User = {
      id: 'user-1',
      phone: '+905321234567',
      accountType: 'individual',
      status: 'active',
      createdAt: new Date(),
      updatedAt: new Date(),
    };
    findById.mockResolvedValue(user);

    await expect(controller.me(auth)).resolves.toEqual({
      id: 'user-1',
      phone: '+905321234567',
      accountType: 'individual',
    });
    expect(findById).toHaveBeenCalledWith('user-1');
  });

  it('responds 401 when the account no longer exists', async () => {
    findById.mockResolvedValue(null);

    await expect(controller.me(auth)).rejects.toBeInstanceOf(
      UnauthorizedException,
    );
  });
});
