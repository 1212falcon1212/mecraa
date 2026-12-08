import { HttpException } from '@nestjs/common';
import type { ConfigService } from '@nestjs/config';
import type { EnvironmentVariables } from '../config/env.validation.js';
import type { User } from '../users/user.entity.js';
import type { UsersService } from '../users/users.service.js';
import { AuthService } from './auth.service.js';
import type { OtpService } from './otp.service.js';
import type { SessionService } from './session.service.js';

const PHONE = '+905321234567';

function user(overrides: Partial<User> = {}): User {
  return {
    id: '5b6f0c7e-6f0a-4d53-9d4e-0d5b8f1f3a11',
    phone: PHONE,
    accountType: 'individual',
    status: 'active',
    username: null,
    email: null,
    emailVerifiedAt: null,
    passwordHash: null,
    failedLogins: 0,
    lockedUntil: null,
    displayName: null,
    bio: null,
    districtId: null,
    districtSource: null,
    districtUpdatedAt: null,
    createdAt: new Date(),
    updatedAt: new Date(),
    ...overrides,
  };
}

describe('AuthService.verifyOtp', () => {
  const verify = vi.fn();
  const findOrCreateByPhone = vi.fn();
  const toResponse = vi.fn();
  const start = vi.fn();
  const findByPhone = vi.fn();
  const findById = vi.fn();
  let service: AuthService;

  beforeEach(() => {
    vi.resetAllMocks();
    start.mockResolvedValue({
      accessToken: 'access',
      refreshToken: 'refresh',
      accessTokenExpiresInSeconds: 900,
    });
    service = new AuthService(
      { verify } as unknown as OtpService,
      { start } as unknown as SessionService,
      {
        findOrCreateByPhone,
        findByPhone,
        findById,
        toResponse,
      } as unknown as UsersService,
      { get: vi.fn() } as unknown as ConfigService<EnvironmentVariables, true>,
    );
    findByPhone.mockResolvedValue(null);
    findById.mockResolvedValue(null);
    toResponse.mockImplementation((u: User) =>
      Promise.resolve({
        id: u.id,
        phone: u.phone,
        accountType: u.accountType,
        district: null,
      }),
    );
  });

  it('creates the account on first sign-in and starts a session', async () => {
    findOrCreateByPhone.mockResolvedValue({ user: user(), created: true });

    const session = await service.verifyOtp({
      phone: PHONE,
      code: '123456',
      platform: 'ios',
      deviceName: 'iPhone',
    });

    expect(verify).toHaveBeenCalledWith(PHONE, '123456');
    expect(start).toHaveBeenCalledWith(user().id, {
      platform: 'ios',
      name: 'iPhone',
    });
    expect(session).toEqual({
      accessToken: 'access',
      refreshToken: 'refresh',
      accessTokenExpiresInSeconds: 900,
      user: {
        id: user().id,
        phone: PHONE,
        accountType: 'individual',
        district: null,
      },
      isNewUser: true,
    });
  });

  it('does not touch accounts or sessions when the code is wrong', async () => {
    verify.mockRejectedValue(new HttpException('otp_invalid', 400));

    await expect(
      service.verifyOtp({ phone: PHONE, code: '000000' }),
    ).rejects.toBeInstanceOf(HttpException);
    expect(findOrCreateByPhone).not.toHaveBeenCalled();
    expect(start).not.toHaveBeenCalled();
  });

  it('refuses to sign in a suspended account', async () => {
    findOrCreateByPhone.mockResolvedValue({
      user: user({ status: 'suspended' }),
      created: false,
    });

    const failure = await service
      .verifyOtp({ phone: PHONE, code: '123456' })
      .catch((error: unknown) => error);

    expect(failure).toBeInstanceOf(HttpException);
    expect((failure as HttpException).getStatus()).toBe(403);
    expect(start).not.toHaveBeenCalled();
  });

  it('does not sign in to an account that has a password, nor spend the code', async () => {
    findByPhone.mockResolvedValue(user({ passwordHash: 'scrypt$...' }));

    const failure = await service
      .verifyOtp({ phone: PHONE, code: '123456' })
      .catch((error: unknown) => error);

    expect((failure as HttpException).getStatus()).toBe(409);
    expect(verify).not.toHaveBeenCalled();
    expect(start).not.toHaveBeenCalled();
  });
});
