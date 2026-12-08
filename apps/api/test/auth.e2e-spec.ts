import { INestApplication } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types.js';
import { DataSource } from 'typeorm';
import { AppModule } from './../src/app.module.js';
import { configureApp } from './../src/app.setup.js';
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
  let maxLogins: number;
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
    configureApp(app);
    await app.init();

    dataSource = app.get(DataSource);
    const config = app.get(ConfigService);
    maxAttempts = Number(config.get('OTP_MAX_ATTEMPTS'));
    maxPerHour = Number(config.get('OTP_MAX_PER_HOUR'));
    maxLogins = Number(config.get('LOGIN_MAX_ATTEMPTS'));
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
        email: null,
        hasPassword: false,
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

  describe('passwords', () => {
    const PASSWORD = 'e2e-password-1';
    const bearer = (token: string) => ({ Authorization: `Bearer ${token}` });

    function suffix(): string {
      return Math.floor(Math.random() * 1e9).toString(36);
    }

    /** Opens an account and completes its registration. */
    async function register(password = PASSWORD) {
      const phone = newPhone();
      const session = await signIn(phone);
      const tag = suffix();
      const username = `e2e_auth_${tag}`;
      const email = `E2E.Auth.${tag}@Example.com`;
      await http()
        .patch('/users/me')
        .set(bearer(session.accessToken))
        .send({ username, displayName: 'E2E', email })
        .expect(200);
      await http()
        .put('/auth/password')
        .set(bearer(session.accessToken))
        .send({ password })
        .expect(204);
      return { phone, username, email, session };
    }

    const login = (identifier: string, password = PASSWORD) =>
      http().post('/auth/login').send({ identifier, password });

    it('signs in with the phone number, the username or the e-mail address', async () => {
      const account = await register();

      for (const identifier of [
        account.phone,
        account.phone.replace('+90', '0'),
        account.username,
        account.username.toUpperCase(),
        account.email,
        account.email.toLowerCase(),
      ]) {
        const response = await login(identifier).expect(200);
        expect(response.body.user).toMatchObject({
          id: account.session.user.id,
          email: account.email.toLowerCase(),
          hasPassword: true,
        });
        expect(response.body.isNewUser).toBe(false);
        await http()
          .get('/users/me')
          .set(bearer(response.body.accessToken as string))
          .expect(200);
      }
    });

    it('stores only a salted hash of the password', async () => {
      const account = await register();

      const [row]: [{ password_hash: string }] = await dataSource.query(
        'SELECT password_hash FROM users WHERE phone = $1',
        [account.phone],
      );
      expect(row.password_hash.startsWith('scrypt$')).toBe(true);
      expect(row.password_hash).not.toContain(PASSWORD);

      const me = await http()
        .get('/users/me')
        .set(bearer(account.session.accessToken))
        .expect(200);
      expect(JSON.stringify(me.body)).not.toContain('scrypt');
    });

    it('answers a wrong password and an unknown name the same way', async () => {
      const account = await register();

      const wrong = await login(account.username, 'not-the-password');
      const unknown = await login(`nobody_${suffix()}`, PASSWORD);
      const noPassword = await login(newPhone(), PASSWORD);

      for (const response of [wrong, unknown, noPassword]) {
        expect(response.status).toBe(401);
        expect(response.body.code).toBe('invalid_credentials');
      }
      expect(wrong.body).toEqual(unknown.body);
    });

    it('locks sign-in after too many wrong passwords, even for the right one', async () => {
      const account = await register();

      for (let attempt = 0; attempt < maxLogins; attempt++) {
        await login(account.username, 'not-the-password').expect(401);
      }

      const locked = await login(account.username).expect(429);
      expect(locked.body.code).toBe('login_locked');
      expect(locked.body.retryAfterSeconds).toBeGreaterThan(0);

      await dataSource.query(
        `UPDATE users SET locked_until = now() - interval '1 second' WHERE phone = $1`,
        [account.phone],
      );
      await login(account.username).expect(200);
    });

    it('forgets wrong attempts after a successful sign-in', async () => {
      const account = await register();

      for (let attempt = 0; attempt < maxLogins - 1; attempt++) {
        await login(account.username, 'not-the-password').expect(401);
      }
      await login(account.username).expect(200);
      await login(account.username, 'not-the-password').expect(401);
      await login(account.username).expect(200);
    });

    it('does not let an SMS code sign in to an account that has a password', async () => {
      const account = await register();
      await ageCodes(account.phone, 120);

      const refused = await http()
        .post('/auth/otp/request')
        .send({ phone: account.phone })
        .expect(409);
      expect(refused.body.code).toBe('phone_registered');

      // A code asked for to reset the password opens no session either.
      await http()
        .post('/auth/otp/request')
        .send({ phone: account.phone, purpose: 'reset' })
        .expect(200);
      const code = sms.codes.get(account.phone);
      const verify = await http()
        .post('/auth/otp/verify')
        .send({ phone: account.phone, code })
        .expect(409);
      expect(verify.body.code).toBe('phone_registered');
    });

    it('resets a forgotten password by SMS code and ends every session', async () => {
      const account = await register();
      const other = (await login(account.username).expect(200)).body as {
        accessToken: string;
        refreshToken: string;
      };
      await ageCodes(account.phone, 120);

      await http()
        .post('/auth/otp/request')
        .send({ phone: account.phone, purpose: 'reset' })
        .expect(200);
      const code = sms.codes.get(account.phone)!;

      await http()
        .post('/auth/password/reset')
        .send({ phone: account.phone, code, password: 'short' })
        .expect(400);
      await http()
        .post('/auth/password/reset')
        .send({
          phone: account.phone,
          code: wrongCode(code),
          password: 'a-new-password',
        })
        .expect(400);

      const reset = await http()
        .post('/auth/password/reset')
        .send({ phone: account.phone, code, password: 'a-new-password' })
        .expect(200);
      expect(reset.body.user.id).toBe(account.session.user.id);

      await http()
        .get('/users/me')
        .set(bearer(reset.body.accessToken as string))
        .expect(200);
      for (const old of [account.session, other]) {
        await http().get('/users/me').set(bearer(old.accessToken)).expect(401);
        await http()
          .post('/auth/refresh')
          .send({ refreshToken: old.refreshToken })
          .expect(401);
      }
      await login(account.username).expect(401);
      await login(account.username, 'a-new-password').expect(200);
    });

    it('sends no reset code to a number without an account', async () => {
      const response = await http()
        .post('/auth/otp/request')
        .send({ phone: newPhone(), purpose: 'reset' })
        .expect(404);
      expect(response.body.code).toBe('account_not_found');
    });

    it('changes the password only with the current one, ending other sessions', async () => {
      const account = await register();
      const other = (await login(account.username).expect(200)).body as {
        accessToken: string;
      };
      const mine = account.session.accessToken;

      await http()
        .put('/auth/password')
        .send({ password: 'a-new-password' })
        .expect(401);
      const refused = await http()
        .put('/auth/password')
        .set(bearer(mine))
        .send({ password: 'a-new-password' })
        .expect(403);
      expect(refused.body.code).toBe('current_password_invalid');
      await http()
        .put('/auth/password')
        .set(bearer(mine))
        .send({ password: 'a-new-password', currentPassword: 'wrong-one' })
        .expect(403);
      await http()
        .put('/auth/password')
        .set(bearer(mine))
        .send({ password: 'short', currentPassword: PASSWORD })
        .expect(400);

      await http()
        .put('/auth/password')
        .set(bearer(mine))
        .send({ password: 'a-new-password', currentPassword: PASSWORD })
        .expect(204);

      await http().get('/users/me').set(bearer(mine)).expect(200);
      await http().get('/users/me').set(bearer(other.accessToken)).expect(401);
      await login(account.username, 'a-new-password').expect(200);
    });

    it('keeps e-mail addresses unique, whatever their case', async () => {
      const account = await register();
      const second = await signIn(newPhone());

      const invalid = await http()
        .patch('/users/me')
        .set(bearer(second.accessToken))
        .send({ email: 'not-an-email' })
        .expect(400);
      expect(invalid.body.code).toBeUndefined();

      const taken = await http()
        .patch('/users/me')
        .set(bearer(second.accessToken))
        .send({ email: account.email.toUpperCase() })
        .expect(409);
      expect(taken.body.code).toBe('email_taken');

      const nameTaken = await http()
        .patch('/users/me')
        .set(bearer(second.accessToken))
        .send({ username: account.username })
        .expect(409);
      expect(nameTaken.body.code).toBe('username_taken');
    });
  });
});
