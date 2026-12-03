import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types.js';
import { DataSource } from 'typeorm';
import { AppModule } from './../src/app.module.js';
import { SmsSender } from './../src/auth/sms/sms-sender.js';

class CapturingSmsSender extends SmsSender {
  readonly codes = new Map<string, string>();

  send(phone: string, message: string): Promise<void> {
    this.codes.set(phone, /\d{6}/.exec(message)?.[0] ?? '');
    return Promise.resolve();
  }
}

interface UserBody {
  id: string;
  phone: string;
  accountType: string;
  username: string | null;
  displayName: string | null;
  bio: string | null;
  district: unknown;
  stats: { engagementScore: number; postCount: number; networkCount: number };
}

describe('Profile (e2e)', () => {
  let app: INestApplication<App>;
  let dataSource: DataSource;
  const sms = new CapturingSmsSender();
  const usedPhones: string[] = [];

  const http = () => request(app.getHttpServer());

  async function signIn(): Promise<{ token: string; userId: string }> {
    const subscriber = Math.floor(Math.random() * 1e7)
      .toString()
      .padStart(7, '0');
    const phone = `+90500${subscriber}`;
    usedPhones.push(phone);
    await http().post('/auth/otp/request').send({ phone }).expect(200);
    const response = await http()
      .post('/auth/otp/verify')
      .send({ phone, code: sms.codes.get(phone) })
      .expect(200);
    const body = response.body as { accessToken: string; user: UserBody };
    return { token: body.accessToken, userId: body.user.id };
  }

  /** A name no other test or earlier run has used. */
  function newUsername(): string {
    return `e2e_${Math.random().toString(36).slice(2, 12)}`;
  }

  const patch = (token: string, body: object) =>
    http()
      .patch('/users/me')
      .set('Authorization', `Bearer ${token}`)
      .send(body);

  const me = async (token: string): Promise<UserBody> => {
    const response = await http()
      .get('/users/me')
      .set('Authorization', `Bearer ${token}`)
      .expect(200);
    return response.body as UserBody;
  };

  const availability = (token: string, username: string) =>
    http()
      .get('/users/username-availability')
      .query({ username })
      .set('Authorization', `Bearer ${token}`);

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
  });

  afterAll(async () => {
    await dataSource.query('DELETE FROM users WHERE phone = ANY($1)', [
      usedPhones,
    ]);
    await app.close();
  });

  describe('PATCH /users/me', () => {
    it('requires a session', async () => {
      await http().patch('/users/me').send({ displayName: 'X' }).expect(401);
    });

    it('starts empty and saves the profile', async () => {
      const { token, userId } = await signIn();
      expect(await me(token)).toMatchObject({
        username: null,
        displayName: null,
        bio: null,
        stats: { engagementScore: 0, postCount: 0, networkCount: 0 },
      });
      const username = newUsername();

      const response = await patch(token, {
        username,
        displayName: 'Kerem Deniz',
        bio: 'Kıyı fotoğrafçılığı.',
      }).expect(200);

      const expected = {
        id: userId,
        username,
        displayName: 'Kerem Deniz',
        bio: 'Kıyı fotoğrafçılığı.',
      };
      expect(response.body).toMatchObject(expected);
      expect(await me(token)).toMatchObject(expected);
    });

    it('changes only the fields that were sent', async () => {
      const { token } = await signIn();
      const username = newUsername();
      await patch(token, { username, displayName: 'Ada', bio: 'Merhaba' });

      await patch(token, { displayName: 'Ada Yıldız' }).expect(200);

      expect(await me(token)).toMatchObject({
        username,
        displayName: 'Ada Yıldız',
        bio: 'Merhaba',
      });
    });

    it('stores usernames in lower case and tidies whitespace', async () => {
      const { token } = await signIn();
      const username = newUsername();

      const response = await patch(token, {
        username: `  ${username.toUpperCase()} `,
        displayName: '  Ada   Yıldız ',
        bio: '  Merhaba  ',
      }).expect(200);

      expect(response.body).toMatchObject({
        username,
        displayName: 'Ada Yıldız',
        bio: 'Merhaba',
      });
    });

    it('clears the bio when it is sent empty', async () => {
      const { token } = await signIn();
      await patch(token, { bio: 'Merhaba' }).expect(200);

      await patch(token, { bio: '' }).expect(200);

      expect((await me(token)).bio).toBeNull();
    });

    it('keeps usernames unique regardless of case', async () => {
      const first = await signIn();
      const second = await signIn();
      const username = newUsername();
      await patch(first.token, { username }).expect(200);

      const response = await patch(second.token, {
        username: username.toUpperCase(),
      }).expect(409);

      expect((response.body as { code: string }).code).toBe('username_taken');
      expect((await me(second.token)).username).toBeNull();
    });

    it('gives a contested username to exactly one of two users', async () => {
      const first = await signIn();
      const second = await signIn();
      const username = newUsername();

      const results = await Promise.all([
        patch(first.token, { username }),
        patch(second.token, { username }),
      ]);

      expect(results.map((r) => r.status).sort((a, b) => a - b)).toEqual([
        200, 409,
      ]);
    });

    it('lets a user keep their own username and frees the old one', async () => {
      const first = await signIn();
      const second = await signIn();
      const oldName = newUsername();
      await patch(first.token, { username: oldName }).expect(200);
      await patch(first.token, { username: oldName }).expect(200);

      await patch(first.token, { username: newUsername() }).expect(200);

      await patch(second.token, { username: oldName }).expect(200);
    });

    it('only ever changes the signed-in user', async () => {
      const first = await signIn();
      const second = await signIn();
      await patch(first.token, { displayName: 'Birinci' }).expect(200);

      // Fields that would address another account are rejected outright.
      await patch(second.token, {
        id: first.userId,
        displayName: 'Saldırgan',
      }).expect(400);
      await patch(second.token, { displayName: 'İkinci' }).expect(200);

      expect((await me(first.token)).displayName).toBe('Birinci');
    });

    it('rejects a reserved username', async () => {
      const { token } = await signIn();

      const response = await patch(token, { username: 'Mecraa' }).expect(400);

      expect((response.body as { code: string }).code).toBe(
        'username_reserved',
      );
    });

    it.each([
      ['a short username', { username: 'ab' }],
      ['a username with Turkish letters', { username: 'çağrı' }],
      ['a username with spaces', { username: 'kerem deniz' }],
      ['a username ending in a dot', { username: 'kerem.' }],
      ['a username longer than 30', { username: 'a'.repeat(31) }],
      ['an empty display name', { displayName: '   ' }],
      ['a display name longer than 50', { displayName: 'a'.repeat(51) }],
      ['a bio longer than 150', { bio: 'a'.repeat(151) }],
      ['a non-text bio', { bio: 5 }],
      ['fields the user may not set', { phone: '+905320000000' }],
      ['an account type change', { accountType: 'corporate' }],
    ])('rejects %s', async (_label, body) => {
      const { token } = await signIn();

      await patch(token, body).expect(400);
    });

    it('accepts a bio of exactly 150 characters', async () => {
      const { token } = await signIn();

      await patch(token, { bio: 'ş'.repeat(150) }).expect(200);
    });
  });

  describe('GET /users/me', () => {
    it('returns exactly the documented fields', async () => {
      const { token } = await signIn();

      expect(Object.keys(await me(token)).sort()).toEqual([
        'accountType',
        'bio',
        'displayName',
        'district',
        'id',
        'phone',
        'stats',
        'username',
      ]);
    });
  });

  describe('GET /users/username-availability', () => {
    it('requires a session', async () => {
      await http()
        .get('/users/username-availability')
        .query({ username: 'kerem' })
        .expect(401);
    });

    it('reports a free name as available, normalised', async () => {
      const { token } = await signIn();
      const username = newUsername();

      const response = await availability(token, username.toUpperCase()).expect(
        200,
      );

      expect(response.body).toEqual({ username, available: true });
    });

    it('reports taken, reserved and invalid names', async () => {
      const owner = await signIn();
      const other = await signIn();
      const username = newUsername();
      await patch(owner.token, { username }).expect(200);

      expect((await availability(other.token, username)).body).toEqual({
        username,
        available: false,
        reason: 'taken',
      });
      expect((await availability(other.token, 'admin')).body).toMatchObject({
        available: false,
        reason: 'reserved',
      });
      expect((await availability(other.token, 'a b')).body).toMatchObject({
        available: false,
        reason: 'invalid',
      });
      // The owner may keep their own name.
      expect((await availability(owner.token, username)).body).toMatchObject({
        available: true,
      });
    });

    it('responds 400 without a username', async () => {
      const { token } = await signIn();

      await http()
        .get('/users/username-availability')
        .set('Authorization', `Bearer ${token}`)
        .expect(400);
    });
  });

  describe('GET /users/by-username/:username', () => {
    const profileOf = (token: string, username: string) =>
      http()
        .get(`/users/by-username/${encodeURIComponent(username)}`)
        .set('Authorization', `Bearer ${token}`);

    async function userWithProfile(): Promise<{
      token: string;
      userId: string;
      username: string;
    }> {
      const session = await signIn();
      const username = newUsername();
      await patch(session.token, {
        username,
        displayName: 'Defne Kaya',
        bio: 'Ege sabahları.',
      }).expect(200);
      return { ...session, username };
    }

    it('requires a session', async () => {
      await http().get('/users/by-username/anyone').expect(401);
    });

    it('shows the public fields of another user, and nothing else', async () => {
      const defne = await userWithProfile();
      const viewer = await signIn();

      const response = await profileOf(viewer.token, defne.username).expect(
        200,
      );

      expect(response.body).toEqual({
        id: defne.userId,
        username: defne.username,
        displayName: 'Defne Kaya',
        bio: 'Ege sabahları.',
        district: null,
        stats: { engagementScore: 0, postCount: 0, networkCount: 0 },
      });
      // The phone number and account type are private.
      expect(JSON.stringify(response.body)).not.toContain('+90');
    });

    it('includes the district, also for a viewer in another one', async () => {
      const [first, second] = (await dataSource.query(
        'SELECT id, name FROM districts ORDER BY id LIMIT 2',
      )) as { id: number; name: string }[];
      const defne = await userWithProfile();
      const viewer = await signIn();
      const setDistrict = (token: string, districtId: number) =>
        http()
          .put('/users/me/district')
          .set('Authorization', `Bearer ${token}`)
          .send({ districtId })
          .expect(200);
      await setDistrict(defne.token, first.id);
      await setDistrict(viewer.token, second.id);

      const response = await profileOf(viewer.token, defne.username).expect(
        200,
      );

      expect((response.body as UserBody).district).toMatchObject({
        id: first.id,
        name: first.name,
      });
    });

    it('finds the user regardless of letter case', async () => {
      const defne = await userWithProfile();
      const viewer = await signIn();

      const response = await profileOf(
        viewer.token,
        defne.username.toUpperCase(),
      ).expect(200);

      expect((response.body as UserBody).id).toBe(defne.userId);
    });

    it('responds 404 for unknown and impossible names', async () => {
      const viewer = await signIn();

      for (const name of [newUsername(), 'a b', 'şahin', 'me']) {
        const response = await profileOf(viewer.token, name).expect(404);
        expect(response.body).toMatchObject({ code: 'user_not_found' });
      }
    });

    it('hides suspended accounts', async () => {
      const defne = await userWithProfile();
      const viewer = await signIn();
      await dataSource.query(
        "UPDATE users SET status = 'suspended' WHERE id = $1",
        [defne.userId],
      );

      const response = await profileOf(viewer.token, defne.username).expect(
        404,
      );

      expect(response.body).toMatchObject({ code: 'user_not_found' });
    });
  });
});
