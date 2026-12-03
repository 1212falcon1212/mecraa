import { Injectable } from '@nestjs/common';
import { UserResponseDto } from '../users/dto/user-response.dto.js';
import { UsersService } from '../users/users.service.js';
import { authError } from './auth.errors.js';
import type {
  OtpRequestedDto,
  SessionDto,
  TokensDto,
} from './dto/auth-responses.dto.js';
import type { VerifyOtpDto } from './dto/verify-otp.dto.js';
import { OtpService } from './otp.service.js';
import { SessionService } from './session.service.js';

@Injectable()
export class AuthService {
  constructor(
    private readonly otp: OtpService,
    private readonly sessions: SessionService,
    private readonly users: UsersService,
  ) {}

  requestOtp(phone: string): Promise<OtpRequestedDto> {
    return this.otp.request(phone);
  }

  /**
   * Sign-up and sign-in are one flow: a verified phone number signs in to its
   * account, which is created the first time the number is seen.
   */
  async verifyOtp(dto: VerifyOtpDto): Promise<SessionDto> {
    await this.otp.verify(dto.phone, dto.code);

    const { user, created } = await this.users.findOrCreateByPhone(dto.phone);
    if (user.status !== 'active') {
      throw authError(403, 'account_suspended', 'This account is suspended');
    }

    const tokens = await this.sessions.start(user.id, {
      platform: dto.platform,
      name: dto.deviceName,
    });
    return {
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
      accessTokenExpiresInSeconds: tokens.accessTokenExpiresInSeconds,
      user: UserResponseDto.from(user),
      isNewUser: created,
    };
  }

  refresh(refreshToken: string): Promise<TokensDto> {
    return this.sessions.refresh(refreshToken);
  }

  logout(deviceId: string): Promise<void> {
    return this.sessions.revoke(deviceId);
  }
}
