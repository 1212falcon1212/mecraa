import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import type { EnvironmentVariables } from '../config/env.validation.js';
import type { User } from '../users/user.entity.js';
import { UsersService } from '../users/users.service.js';
import { authError } from './auth.errors.js';
import type {
  OtpRequestedDto,
  SessionDto,
  TokensDto,
} from './dto/auth-responses.dto.js';
import type { LoginDto } from './dto/login.dto.js';
import type { ResetPasswordDto, SetPasswordDto } from './dto/password.dto.js';
import type { OtpPurpose } from './dto/request-otp.dto.js';
import type { VerifyOtpDto } from './dto/verify-otp.dto.js';
import { OtpService } from './otp.service.js';
import { hashPassword, verifyPassword } from './password.js';
import { SessionService } from './session.service.js';
import type { DeviceInfo } from './session.service.js';

/**
 * Accounts are opened with a phone number proven by SMS code and signed in
 * to with a password. A code never signs in to an account that has a
 * password: it opens accounts and resets forgotten passwords, nothing else.
 */
@Injectable()
export class AuthService {
  constructor(
    private readonly otp: OtpService,
    private readonly sessions: SessionService,
    private readonly users: UsersService,
    private readonly config: ConfigService<EnvironmentVariables, true>,
  ) {}

  /**
   * Sends a code to open an account with, or to reset a password with. No
   * SMS goes to a number the code would be of no use to.
   */
  async requestOtp(
    phone: string,
    purpose: OtpPurpose = 'register',
  ): Promise<OtpRequestedDto> {
    const user = await this.users.findByPhone(phone);
    if (purpose === 'register' && user?.passwordHash) {
      throw phoneRegistered();
    }
    if (purpose === 'reset' && !user) {
      throw authError(
        404,
        'account_not_found',
        'No account uses this phone number',
      );
    }
    return this.otp.request(phone);
  }

  /**
   * Opens the account of a verified phone number, or goes on with one whose
   * registration was left unfinished (no password yet).
   */
  async verifyOtp(dto: VerifyOtpDto): Promise<SessionDto> {
    // Before the code is spent: a registered number keeps its code for a
    // password reset.
    if ((await this.users.findByPhone(dto.phone))?.passwordHash) {
      throw phoneRegistered();
    }
    await this.otp.verify(dto.phone, dto.code);

    const { user, created } = await this.users.findOrCreateByPhone(dto.phone);
    if (user.passwordHash) {
      throw phoneRegistered();
    }
    return this.startSession(user, dto, created);
  }

  /** Signs in with a phone number, username or e-mail, and the password. */
  async login(dto: LoginDto): Promise<SessionDto> {
    const user = await this.users.findByIdentifier(dto.identifier);
    if (user?.lockedUntil && user.lockedUntil > new Date()) {
      throw authError(
        429,
        'login_locked',
        'Too many wrong passwords; sign-in is locked for a while',
        {
          retryAfterSeconds: Math.ceil(
            (user.lockedUntil.getTime() - Date.now()) / 1000,
          ),
        },
      );
    }

    // Also runs for a name nobody has, so the answer and the time it takes
    // do not tell which of the two was wrong.
    const matches = await verifyPassword(
      dto.password,
      user?.passwordHash ?? null,
    );
    if (!user || !matches) {
      if (user?.passwordHash) {
        await this.users.recordFailedLogin(
          user.id,
          this.config.get('LOGIN_MAX_ATTEMPTS', { infer: true }),
          this.config.get('LOGIN_LOCK_SECONDS', { infer: true }),
        );
      }
      throw authError(
        401,
        'invalid_credentials',
        'The sign-in details are wrong',
      );
    }

    if (user.failedLogins > 0 || user.lockedUntil) {
      await this.users.clearFailedLogins(user.id);
    }
    return this.startSession(user, dto, false);
  }

  /**
   * Sets a new password for the account of a phone number proven by code.
   * Every session of the account ends; the caller gets a new one.
   */
  async resetPassword(dto: ResetPasswordDto): Promise<SessionDto> {
    await this.otp.verify(dto.phone, dto.code);
    const user = await this.users.findByPhone(dto.phone);
    if (!user) {
      throw authError(
        404,
        'account_not_found',
        'No account uses this phone number',
      );
    }
    await this.users.setPasswordHash(user.id, await hashPassword(dto.password));
    await this.sessions.revokeAll(user.id);
    return this.startSession(user, dto, false);
  }

  /**
   * Sets the first password of a signed-in account, or changes it. Changing
   * needs the current one and ends the account's other sessions.
   */
  async setPassword(
    userId: string,
    deviceId: string,
    dto: SetPasswordDto,
  ): Promise<void> {
    const user = await this.users.findById(userId);
    if (!user) {
      throw authError(401, 'unauthorized', 'Unauthorized');
    }
    if (user.passwordHash) {
      const matches = await verifyPassword(
        dto.currentPassword ?? '',
        user.passwordHash,
      );
      if (!matches) {
        throw authError(
          403,
          'current_password_invalid',
          'The current password is wrong',
        );
      }
    }
    await this.users.setPasswordHash(user.id, await hashPassword(dto.password));
    if (user.passwordHash) {
      await this.sessions.revokeAll(user.id, deviceId);
    }
  }

  refresh(refreshToken: string): Promise<TokensDto> {
    return this.sessions.refresh(refreshToken);
  }

  logout(deviceId: string): Promise<void> {
    return this.sessions.revoke(deviceId);
  }

  private async startSession(
    user: User,
    device: { platform?: DeviceInfo['platform']; deviceName?: string },
    isNewUser: boolean,
  ): Promise<SessionDto> {
    if (user.status !== 'active') {
      throw authError(403, 'account_suspended', 'This account is suspended');
    }
    const tokens = await this.sessions.start(user.id, {
      platform: device.platform,
      name: device.deviceName,
    });
    return {
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
      accessTokenExpiresInSeconds: tokens.accessTokenExpiresInSeconds,
      user: await this.users.toResponse(
        (await this.users.findById(user.id)) ?? user,
      ),
      isNewUser,
    };
  }
}

function phoneRegistered() {
  return authError(
    409,
    'phone_registered',
    'This phone number already has an account; sign in with its password',
  );
}
