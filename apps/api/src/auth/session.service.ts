import { randomUUID } from 'node:crypto';
import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { InjectRepository } from '@nestjs/typeorm';
import { isUUID } from 'class-validator';
import { IsNull, Not, Repository } from 'typeorm';
import type { EnvironmentVariables } from '../config/env.validation.js';
import type { AuthContext } from './auth-context.js';
import { authError } from './auth.errors.js';
import type { TokensDto } from './dto/auth-responses.dto.js';
import { Device } from './entities/device.entity.js';
import type { DevicePlatform } from './entities/device.entity.js';
import {
  digestsEqual,
  generateRefreshSecret,
  hashRefreshSecret,
} from './secrets.js';

const DAY_MS = 24 * 60 * 60 * 1000;

interface AccessTokenPayload {
  sub: string;
  /** Device (session) id. */
  did: string;
}

export interface DeviceInfo {
  platform?: DevicePlatform;
  name?: string;
}

/**
 * Issues, rotates and revokes sessions. One row in `devices` is one signed-in
 * device. The refresh token is `<deviceId>.<secret>`; only a hash of the
 * secret is stored, and it is replaced on every refresh.
 */
@Injectable()
export class SessionService {
  constructor(
    @InjectRepository(Device) private readonly devices: Repository<Device>,
    private readonly jwt: JwtService,
    private readonly config: ConfigService<EnvironmentVariables, true>,
  ) {}

  /** Starts a session for a user on a new device. */
  async start(userId: string, info: DeviceInfo = {}): Promise<TokensDto> {
    const now = new Date();
    const secret = generateRefreshSecret();
    const device = await this.devices.save(
      this.devices.create({
        id: randomUUID(),
        userId,
        refreshTokenHash: hashRefreshSecret(secret),
        refreshExpiresAt: this.refreshExpiry(now),
        platform: info.platform ?? null,
        name: info.name ?? null,
        lastUsedAt: now,
        revokedAt: null,
      }),
    );
    return this.tokens(userId, device.id, secret);
  }

  /**
   * Exchanges a refresh token for a new pair. Presenting a token that has
   * already been rotated away means it was copied, so the whole session is
   * revoked and the real device has to sign in again.
   */
  async refresh(refreshToken: string): Promise<TokensDto> {
    const separator = refreshToken.indexOf('.');
    const deviceId = refreshToken.slice(0, separator);
    const secret = refreshToken.slice(separator + 1);
    if (separator < 0 || !isUUID(deviceId) || secret.length === 0) {
      throw sessionExpired();
    }

    const now = new Date();
    const device = await this.devices.findOneBy({ id: deviceId });
    if (!device || device.revokedAt || device.refreshExpiresAt <= now) {
      throw sessionExpired();
    }

    const presentedHash = hashRefreshSecret(secret);
    if (!digestsEqual(presentedHash, device.refreshTokenHash)) {
      await this.revoke(device.id);
      throw sessionExpired();
    }

    const nextSecret = generateRefreshSecret();
    const rotated = await this.devices.update(
      {
        id: device.id,
        refreshTokenHash: presentedHash,
        revokedAt: IsNull(),
      },
      {
        refreshTokenHash: hashRefreshSecret(nextSecret),
        refreshExpiresAt: this.refreshExpiry(now),
        lastUsedAt: now,
      },
    );
    if (!rotated.affected) {
      // Lost a race against another refresh with the same token.
      await this.revoke(device.id);
      throw sessionExpired();
    }

    return this.tokens(device.userId, device.id, nextSecret);
  }

  /** Ends the session; its phone stops receiving pushes. */
  async revoke(deviceId: string): Promise<void> {
    await this.devices.update(
      { id: deviceId, revokedAt: IsNull() },
      { revokedAt: new Date(), pushToken: null },
    );
  }

  /** Ends every session of the user, except `keepDeviceId` if given. */
  async revokeAll(userId: string, keepDeviceId?: string): Promise<void> {
    await this.devices.update(
      {
        userId,
        revokedAt: IsNull(),
        ...(keepDeviceId ? { id: Not(keepDeviceId) } : {}),
      },
      { revokedAt: new Date(), pushToken: null },
    );
  }

  /**
   * Remembers where pushes for this session go; null forgets it. A token
   * names one installation of the app, so any other session that held it
   * (someone else signed in on that phone before) loses it.
   */
  async setPushToken(deviceId: string, token: string | null): Promise<void> {
    await this.devices.manager.transaction(async (manager) => {
      if (token !== null) {
        await manager.update(Device, { pushToken: token }, { pushToken: null });
      }
      await manager.update(Device, { id: deviceId }, { pushToken: token });
    });
  }

  /** Push tokens of the user's open sessions. */
  async pushTokens(userId: string): Promise<string[]> {
    const devices = await this.devices.find({
      where: { userId, revokedAt: IsNull(), pushToken: Not(IsNull()) },
    });
    return devices.flatMap((device) => device.pushToken ?? []);
  }

  /** Validates an access token and that its session is still open. */
  async verifyAccessToken(token: string): Promise<AuthContext> {
    let payload: AccessTokenPayload;
    try {
      payload = await this.jwt.verifyAsync<AccessTokenPayload>(token);
    } catch {
      throw authError(
        401,
        'unauthorized',
        'Access token is invalid or expired',
      );
    }

    const device = await this.devices.findOneBy({ id: payload.did });
    if (!device || device.revokedAt || device.userId !== payload.sub) {
      throw authError(401, 'unauthorized', 'The session has ended');
    }
    return { userId: payload.sub, deviceId: payload.did };
  }

  private async tokens(
    userId: string,
    deviceId: string,
    refreshSecret: string,
  ): Promise<TokensDto> {
    const payload: AccessTokenPayload = { sub: userId, did: deviceId };
    return {
      accessToken: await this.jwt.signAsync(payload),
      refreshToken: `${deviceId}.${refreshSecret}`,
      accessTokenExpiresInSeconds: this.config.get('ACCESS_TOKEN_TTL_SECONDS', {
        infer: true,
      }),
    };
  }

  private refreshExpiry(from: Date): Date {
    const days = this.config.get('REFRESH_TOKEN_TTL_DAYS', { infer: true });
    return new Date(from.getTime() + days * DAY_MS);
  }
}

function sessionExpired() {
  return authError(401, 'session_expired', 'The session has expired');
}
