import { INestApplication, ValidationPipe } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types.js';
import { DataSource } from 'typeorm';
import { AppModule } from './../src/app.module.js';
import { SmsSender } from './../src/auth/sms/sms-sender.js';

/** Captures verification codes instead of sending them. */
class CapturingSmsSender extends SmsSender {
  readonly codes = new Map<string, string>();
  failNext = false;

  send(phone: string, message: string): Promise<void> {
    if (this.failNext) {
      this.failNext = false;
      return Promise.reject(new Error('provider down'));
    }
    const code = /\d{6}/.exec(message)?.[0];
    if (!code) {
      throw new Error(`No code in SMS: ${message}`);
    }
    this.codes.set(phone, code);
    return Promise.resolve();
  }
}

// Runs against the real database from infra/docker-compose.yml. Every test
// uses its own random phone number and the rows are removed afterwards.
describe('Auth (e2e)', () => {
  let app: INestApplication<App>;
  let dataSource: DataSource;
  let maxAttempts: number;
  let maxPerHour: number;
  const sms = new CapturingSmsSender();
  const usedPhones: string[] = [];

  const http = () => request(app.getHttpServer());

  function newPhone(): string {
    const subscriber = Math.floor(Math.random() * 1e7)
      .toString()
      .padStart(7, '0');
    // 500 is not an operator prefix, so these never collide with real users.
    const phone = `+90500${subscriber}`;
    usedPhones.push(phone);
    return phone;
  }

  async function requestCode(phone: string): Promise<string> {
    await http().post('/auth/otp/request').send({ phone }).expect(200);
    const code = sms.codes.get(phone);
    if (!code) {
      throw new Error('No code captured');
    }
    return code;
  }

  function wrongCode(code: string): string {
    return code === '000000' ? '000001' : '000000';
  }

  async function signIn(phone: string) {
    const code = await requestCode(phone);
    const response = await http()
      .post('/auth/otp/verify')
      .send({ phone, code, platform: 'ios', deviceName: 'e2e' })
      .expect(200);
    return response.body as {
      accessToken: string;
      refreshToken: string;
      accessTokenExpiresInSeconds: number;
      isNewUser: boolean;
      user: { id: string; phone: string; accountType: string };
    };
  }

  /** Moves a phone number's codes into the past to get around the resend wait. */
  async function ageCodes(phone: string, seconds: number): Promise<void> {
    await dataSource.query(
      `UPDATE otp_codes SET created_at = created_at - make_interval(secs => $2) WHERE phone = $1`,
      [phone, seconds],
    );
  }

  beforeAll(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    })
      .overrideProvider(SmsSender)
      .useValue(sms)
      .compile();

    app = moduleFixture.createNestApplication();
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    await app.init();

    dataSource = app.get(DataSource);
    const config = app.get(ConfigService);
    maxAttempts = Number(config.get('OTP_MAX_ATTEMPTS'));
    maxPerHour = Number(config.get('OTP_MAX_PER_HOUR'));
  });

  afterAll(async () => {
    await dataSource.query('DELETE FROM users WHERE phone = ANY($1)', [
      usedPhones,
    ]);
    await dataSource.query('DELETE FROM otp_codes WHERE phone = ANY($1)', [
      usedPhones,
    ]);
    await app.close();
  });

  describe('requesting a code', () => {
    it('rejects numbers that are not Turkish mobile numbers', async () => {
      for (const phone of ['', '12345', '+15551234567', '02121234567']) {
        await http().post('/auth/otp/request').send({ phone }).expect(400);
      }
    });

    it('accepts local formats and stores only a hash of the code', async () => {
      const phone = newPhone();
      const local = `0${phone.slice(3, 6)} ${phone.slice(6, 9)} ${phone.slice(9)}`;

      const response = await http()
        .post('/auth/otp/request')
        .send({ phone: local })
        .expect(200);

      expect(response.body).toEqual({
        expiresInSeconds: expect.any(Number),
        resendInSeconds: expect.any(Number),
      });
      const code = sms.codes.get(phone);
      expect(code).toMatch(/^\d{6}$/);

      const rows: { code_hash: string }[] = await dataSource.query(
        'SELECT code_hash FROM otp_codes WHERE phone = $1',
        [phone],
      );
      expect(rows).toHaveLength(1);
      expect(rows[0].code_hash).toMatch(/^[0-9a-f]{64}$/);
      expect(rows[0].code_hash).not.toContain(code);
    });

    it('makes the caller wait before sending another code', async () => {
      const phone = newPhone();
      await requestCode(phone);

      const response = await http()
        .post('/auth/otp/request')
        .send({ phone })
        .expect(429);

      expect(response.body.code).toBe('otp_resend_too_soon');
      expect(response.body.retryAfterSeconds).toBeGreaterThan(0);
    });

    it('limits how many codes a phone number gets per hour', async () => {
      const phone = newPhone();
      for (let i = 0; i < maxPerHour; i++) {
        await requestCode(phone);
        await ageCodes(phone, 120);
      }

      const response = await http()
        .post('/auth/otp/request')
        .send({ phone })
        .expect(429);

      expect(response.body.code).toBe('otp_rate_limited');
    });

    it('reports a failed SMS and does not count it against the limits', async () => {
      const phone = newPhone();
      sms.failNext = true;

      const response = await http()
        .post('/auth/otp/request')
        .send({ phone })
        .expect(503);
      expect(response.body.code).toBe('sms_unavailable');

      // No waiting period: the retry goes straight through.
      await requestCode(phone);
    });
  });

  describe('verifying a code', () => {
    it('creates the account on first sign-in and signs in afterwards', async () => {
      const phone = newPhone();

      const first = await signIn(phone);
      expect(first.isNewUser).toBe(true);
      expect(first.user).toEqual({
        id: expect.any(String),
        phone,
        accountType: 'individual',
        username: null,
        displayName: null,
        bio: null,
        avatarUrl: null,
        district: null,
        stats: { engagementScore: 0, postCount: 0, networkCount: 0 },
      });
      expect(first.accessTokenExpiresInSeconds).toBeGreaterThan(0);

      await ageCodes(phone, 120);
      const second = await signIn(phone);
      expect(second.isNewUser).toBe(false);
      expect(second.user.id).toBe(first.user.id);

      const users: unknown[] = await dataSource.query(
        'SELECT id FROM users WHERE phone = $1',
        [phone],
      );
      expect(users).toHaveLength(1);
    });

    it('keeps phone numbers unique at the database level', async () => {
      const phone = newPhone();
      await signIn(phone);

      await expect(
        dataSource.query('INSERT INTO users (phone) VALUES ($1)', [phone]),
      ).rejects.toThrow(/uq_users_phone/);
    });

    it('rejects a wrong code without creating an account', async () => {
      const phone = newPhone();
      const code = await requestCode(phone);

      const response = await http()
        .post('/auth/otp/verify')
        .send({ phone, code: wrongCode(code) })
        .expect(400);

      expect(response.body.code).toBe('otp_invalid');
      expect(response.body.attemptsLeft).toBe(maxAttempts - 1);
      const users: unknown[] = await dataSource.query(
        'SELECT id FROM users WHERE phone = $1',
        [phone],
      );
      expect(users).toHaveLength(0);
    });

    it('locks the code after too many wrong attempts, even for the right code', async () => {
      const phone = newPhone();
      const code = await requestCode(phone);

      for (let i = 0; i < maxAttempts; i++) {
        await http()
          .post('/auth/otp/verify')
          .send({ phone, code: wrongCode(code) })
          .expect(400);
      }

      const response = await http()
        .post('/auth/otp/verify')
        .send({ phone, code })
        .expect(400);
      expect(response.body.code).toBe('otp_attempts_exceeded');
    });

    it('rejects an expired code', async () => {
      const phone = newPhone();
      const code = await requestCode(phone);
      await dataSource.query(
        `UPDATE otp_codes SET expires_at = now() - interval '1 second' WHERE phone = $1`,
        [phone],
      );

      const response = await http()
        .post('/auth/otp/verify')
        .send({ phone, code })
        .expect(400);
      expect(response.body.code).toBe('otp_expired');
    });

    it('accepts a code only once', async () => {
      const phone = newPhone();
      const code = await requestCode(phone);

      await http().post('/auth/otp/verify').send({ phone, code }).expect(200);
      const replay = await http()
        .post('/auth/otp/verify')
        .send({ phone, code })
        .expect(400);
      expect(replay.body.code).toBe('otp_expired');
    });

    it('invalidates the previous code when a new one is sent', async () => {
      const phone = newPhone();
      const oldCode = await requestCode(phone);
      await ageCodes(phone, 120);
      let newCode = await requestCode(phone);
      while (newCode === oldCode) {
        await ageCodes(phone, 120);
        newCode = await requestCode(phone);
      }

      const response = await http()
        .post('/auth/otp/verify')
        .send({ phone, code: oldCode })
        .expect(400);
      expect(response.body.code).toBe('otp_invalid');

      await http()
        .post('/auth/otp/verify')
        .send({ phone, code: newCode })
        .expect(200);
    });

    it('does not accept a code sent to another phone number', async () => {
      const phone = newPhone();
      const other = newPhone();
      const code = await requestCode(phone);
      const otherCode = await requestCode(other);

      await http()
        .post('/auth/otp/verify')
        .send({
          phone: other,
          code: code === otherCode ? wrongCode(code) : code,
        })
        .expect(400);
    });

    it('refuses a suspended account', async () => {
      const phone = newPhone();
      await signIn(phone);
      await dataSource.query(
        `UPDATE users SET status = 'suspended' WHERE phone = $1`,
        [phone],
      );
      await ageCodes(phone, 120);
      const code = await requestCode(phone);

      const response = await http()
        .post('/auth/otp/verify')
        .send({ phone, code })
        .expect(403);
      expect(response.body.code).toBe('account_suspended');
    });
  });

  describe('sessions', () => {
    it('protects routes with the access token', async () => {
      const phone = newPhone();
      const session = await signIn(phone);

      await http().get('/users/me').expect(401);
      await http()
        .get('/users/me')
        .set('Authorization', 'Bearer not-a-token')
        .expect(401);

      const me = await http()
        .get('/users/me')
        .set('Authorization', `Bearer ${session.accessToken}`)
        .expect(200);
      expect(me.body).toEqual(session.user);
    });

    it('stores only a hash of the refresh token', async () => {
      const phone = newPhone();
      const session = await signIn(phone);
      const secret = session.refreshToken.split('.')[1];

      const rows: { refresh_token_hash: string; platform: string }[] =
        await dataSource.query(
          'SELECT refresh_token_hash, platform FROM devices WHERE user_id = $1',
          [session.user.id],
        );
      expect(rows).toHaveLength(1);
      expect(rows[0].platform).toBe('ios');
      expect(rows[0].refresh_token_hash).not.toContain(secret);
    });

    it('rotates the refresh token on every refresh', async () => {
      const phone = newPhone();
      const session = await signIn(phone);

      const refreshed = await http()
        .post('/auth/refresh')
        .send({ refreshToken: session.refreshToken })
        .expect(200);

      expect(refreshed.body.refreshToken).not.toBe(session.refreshToken);
      await http()
        .get('/users/me')
        .set('Authorization', `Bearer ${refreshed.body.accessToken}`)
        .expect(200);
    });

    it('revokes the session when an old refresh token is reused', async () => {
      const phone = newPhone();
      const session = await signIn(phone);
      const refreshed = await http()
        .post('/auth/refresh')
        .send({ refreshToken: session.refreshToken })
        .expect(200);

      const reuse = await http()
        .post('/auth/refresh')
        .send({ refreshToken: session.refreshToken })
        .expect(401);
      expect(reuse.body.code).toBe('session_expired');

      // The legitimate holder of the newer token is signed out as well.
      await http()
        .post('/auth/refresh')
        .send({ refreshToken: refreshed.body.refreshToken })
        .expect(401);
      await http()
        .get('/users/me')
        .set('Authorization', `Bearer ${refreshed.body.accessToken}`)
        .expect(401);
    });

    it('rejects malformed, unknown and expired refresh tokens', async () => {
      const phone = newPhone();
      const session = await signIn(phone);

      for (const refreshToken of [
        'garbage',
        '00000000-0000-4000-8000-000000000000.secret',
        `${session.refreshToken.split('.')[0]}.`,
      ]) {
        await http().post('/auth/refresh').send({ refreshToken }).expect(401);
      }
      await http().post('/auth/refresh').send({}).expect(400);

      const other = await signIn(newPhone());
      await dataSource.query(
        `UPDATE devices SET refresh_expires_at = now() - interval '1 second' WHERE user_id = $1`,
        [other.user.id],
      );
      await http()
        .post('/auth/refresh')
        .send({ refreshToken: other.refreshToken })
        .expect(401);
    });

    it('ends only the current device session on logout', async () => {
      const phone = newPhone();
      const first = await signIn(phone);
      await ageCodes(phone, 120);
      const second = await signIn(phone);

      await http().post('/auth/logout').expect(401);
      await http()
        .post('/auth/logout')
        .set('Authorization', `Bearer ${first.accessToken}`)
        .expect(204);

      await http()
        .get('/users/me')
        .set('Authorization', `Bearer ${first.accessToken}`)
        .expect(401);
      await http()
        .post('/auth/refresh')
        .send({ refreshToken: first.refreshToken })
        .expect(401);

      await http()
        .get('/users/me')
        .set('Authorization', `Bearer ${second.accessToken}`)
        .expect(200);
    });
  });
});
