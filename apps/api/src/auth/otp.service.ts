import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectRepository } from '@nestjs/typeorm';
import { IsNull, MoreThan, Repository } from 'typeorm';
import type { EnvironmentVariables } from '../config/env.validation.js';
import { authError } from './auth.errors.js';
import type { OtpRequestedDto } from './dto/auth-responses.dto.js';
import { OtpCode } from './entities/otp-code.entity.js';
import { digestsEqual, generateOtpCode, hashOtpCode } from './secrets.js';
import { SmsSender } from './sms/sms-sender.js';

const HOUR_MS = 60 * 60 * 1000;

@Injectable()
export class OtpService {
  private readonly logger = new Logger(OtpService.name);

  constructor(
    @InjectRepository(OtpCode) private readonly codes: Repository<OtpCode>,
    private readonly config: ConfigService<EnvironmentVariables, true>,
    private readonly sms: SmsSender,
  ) {}

  /** Issues a new code for the phone number and sends it by SMS. */
  async request(phone: string): Promise<OtpRequestedDto> {
    const ttlSeconds = this.config.get('OTP_TTL_SECONDS', { infer: true });
    const resendSeconds = this.config.get('OTP_RESEND_INTERVAL_SECONDS', {
      infer: true,
    });
    const maxPerHour = this.config.get('OTP_MAX_PER_HOUR', { infer: true });

    const now = new Date();
    const recent = await this.codes.find({
      where: { phone, createdAt: MoreThan(new Date(now.getTime() - HOUR_MS)) },
      order: { createdAt: 'DESC' },
    });

    const latest = recent.at(0);
    if (latest) {
      const wait = resendSeconds - secondsBetween(latest.createdAt, now);
      if (wait > 0) {
        throw authError(
          429,
          'otp_resend_too_soon',
          'A code was sent recently; wait before requesting another',
          { retryAfterSeconds: wait },
        );
      }
    }

    const oldest = recent.at(-1);
    if (oldest && recent.length >= maxPerHour) {
      throw authError(
        429,
        'otp_rate_limited',
        'Too many codes requested for this phone number',
        {
          retryAfterSeconds:
            HOUR_MS / 1000 - secondsBetween(oldest.createdAt, now),
        },
      );
    }

    // Only the newest code can be used.
    await this.codes.update(
      { phone, consumedAt: IsNull() },
      { consumedAt: now },
    );

    const code = generateOtpCode();
    const saved = await this.codes.save(
      this.codes.create({
        phone,
        codeHash: this.hash(phone, code),
        expiresAt: new Date(now.getTime() + ttlSeconds * 1000),
        consumedAt: null,
      }),
    );

    try {
      await this.sms.send(phone, `Mecraa doğrulama kodunuz: ${code}`);
    } catch (error) {
      this.logger.error('Sending the verification SMS failed', error);
      // Do not count an undelivered code against the phone number's limits.
      await this.codes.delete({ id: saved.id });
      throw authError(
        503,
        'sms_unavailable',
        'The verification SMS could not be sent',
      );
    }

    return { expiresInSeconds: ttlSeconds, resendInSeconds: resendSeconds };
  }

  /**
   * Checks a code and consumes it. Resolves only for the correct, unexpired,
   * unused, newest code; every other outcome throws.
   */
  async verify(phone: string, code: string): Promise<void> {
    const maxAttempts = this.config.get('OTP_MAX_ATTEMPTS', { infer: true });
    const now = new Date();

    const latest = await this.codes.findOne({
      where: { phone, consumedAt: IsNull() },
      order: { createdAt: 'DESC' },
    });
    if (!latest || latest.expiresAt <= now) {
      throw authError(400, 'otp_expired', 'The code has expired');
    }

    // Count the attempt before comparing, atomically, so parallel guesses
    // cannot exceed the limit.
    const counted = await this.codes
      .createQueryBuilder()
      .update()
      .set({ attempts: () => 'attempts + 1' })
      .where('id = :id AND attempts < :maxAttempts AND consumed_at IS NULL', {
        id: latest.id,
        maxAttempts,
      })
      .execute();
    if (!counted.affected) {
      throw authError(
        400,
        'otp_attempts_exceeded',
        'Too many wrong attempts; request a new code',
      );
    }

    if (!digestsEqual(this.hash(phone, code), latest.codeHash)) {
      throw authError(400, 'otp_invalid', 'The code is incorrect', {
        attemptsLeft: Math.max(0, maxAttempts - (latest.attempts + 1)),
      });
    }

    const consumed = await this.codes
      .createQueryBuilder()
      .update()
      .set({ consumedAt: now })
      .where('id = :id AND consumed_at IS NULL', { id: latest.id })
      .execute();
    if (!consumed.affected) {
      throw authError(400, 'otp_expired', 'The code has already been used');
    }
  }

  private hash(phone: string, code: string): string {
    return hashOtpCode(
      this.config.get('JWT_SECRET', { infer: true }),
      phone,
      code,
    );
  }
}

function secondsBetween(earlier: Date, later: Date): number {
  return Math.floor((later.getTime() - earlier.getTime()) / 1000);
}
