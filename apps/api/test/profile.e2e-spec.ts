import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import sharp from 'sharp';
import request from 'supertest';
import { App } from 'supertest/types.js';
import { DataSource } from 'typeorm';
import { AppModule } from './../src/app.module.js';
import { configureApp } from './../src/app.setup.js';
import { SmsSender } from './../src/auth/sms/sms-sender.js';
import { importDistricts } from './../src/geo/district-import.js';
import { MAX_PHOTO_BYTES } from './../src/media/photo-processor.js';
import {
  InMemoryMediaStorage,
  MediaStorage,
} from './../src/media/storage/media-storage.js';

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
  avatarUrl: string | null;
  district: unknown;
  stats: { engagementScore: number; postCount: number; networkCount: number };
}

// Away from real districts and from the fixtures of the other e2e suites.
const FIXTURE_PROVINCE = 9994;

describe('Profile (e2e)', () => {
  let app: INestApplication<App>;
  let dataSource: DataSource;
  const sms = new CapturingSmsSender();
  const storage = new InMemoryMediaStorage();
  let jpeg: Buffer;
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
      .overrideProvider(MediaStorage)
      .useValue(storage)
      .compile();

    app = moduleFixture.createNestApplication();
    configureApp(app);
    await app.init();
    dataSource = app.get(DataSource);
    // Two districts of this suite's own; the others come and go with the
    // suites that run beside it.
    const square = (west: number) => ({
      type: 'Polygon' as const,
      coordinates: [
        [
          [west, 0],
          [west + 0.1, 0],
          [west + 0.1, 0.1],
          [west, 0.1],
          [west, 0],
        ],
      ],
    });
    await importDistricts(dataSource, {
      features: ['Erguvan', 'Manolya'].map((name, index) => ({
        properties: {
          name,
          provinceCode: FIXTURE_PROVINCE,
          provinceName: 'E2E Profile',
        },
        geometry: square(7 + index),
      })),
    });
    jpeg = await sharp({
      create: { width: 640, height: 480, channels: 3, background: '#2a7f8f' },
    })
      .jpeg()
      .toBuffer();
  });

  afterAll(async () => {
    await dataSource.query(
      'DELETE FROM media_assets WHERE owner_id IN (SELECT id FROM users WHERE phone = ANY($1))',
      [usedPhones],
    );
    await dataSource.query('DELETE FROM users WHERE phone = ANY($1)', [
      usedPhones,
    ]);
    await dataSource.query('DELETE FROM districts WHERE province_code = $1', [
      FIXTURE_PROVINCE,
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
        'avatarUrl',
        'bio',
        'displayName',
        'district',
        'email',
        'hasPassword',
        'id',
        'phone',
        'stats',
        'username',
      ]);
    });
  });

  describe('profile photo', () => {
    const putAvatar = (token: string, file: Buffer = jpeg) =>
      http()
        .put('/users/me/avatar')
        .set('Authorization', `Bearer ${token}`)
        .attach('file', file, 'avatar.jpg');

    const keyOf = (url: string) => url.replace('memory://media/', '');

    it('requires a session', async () => {
      await http()
        .put('/users/me/avatar')
        .attach('file', jpeg, 'a.jpg')
        .expect(401);
      await http().delete('/users/me/avatar').expect(401);
    });

    it('stores the photo cropped to the avatar card', async () => {
      const { token } = await signIn();
      expect((await me(token)).avatarUrl).toBeNull();

      const response = await putAvatar(token).expect(200);

      const { avatarUrl } = response.body as UserBody;
      expect(avatarUrl).toMatch(/^memory:\/\/media\/avatars\//);
      expect((await me(token)).avatarUrl).toBe(avatarUrl);
      const stored = storage.objects.get(keyOf(avatarUrl!));
      const metadata = await sharp(stored!.body).metadata();
      expect([metadata.width, metadata.height]).toEqual([480, 720]);
    });

    it('shows the photo on the public profile', async () => {
      const owner = await signIn();
      const username = newUsername();
      await patch(owner.token, { username, displayName: 'Defne' }).expect(200);
      const uploaded = (await putAvatar(owner.token).expect(200))
        .body as UserBody;
      const viewer = await signIn();

      const response = await http()
        .get(`/users/by-username/${username}`)
        .set('Authorization', `Bearer ${viewer.token}`)
        .expect(200);

      expect((response.body as UserBody).avatarUrl).toBe(uploaded.avatarUrl);
    });

    it('deletes the photo it replaces', async () => {
      const { token } = await signIn();
      const first = (await putAvatar(token).expect(200)).body as UserBody;

      const second = (await putAvatar(token).expect(200)).body as UserBody;

      expect(second.avatarUrl).not.toBe(first.avatarUrl);
      expect(storage.objects.has(keyOf(first.avatarUrl!))).toBe(false);
      expect(storage.objects.has(keyOf(second.avatarUrl!))).toBe(true);
    });

    it('removes the photo and its stored file', async () => {
      const { token } = await signIn();
      const uploaded = (await putAvatar(token).expect(200)).body as UserBody;

      const response = await http()
        .delete('/users/me/avatar')
        .set('Authorization', `Bearer ${token}`)
        .expect(200);

      expect((response.body as UserBody).avatarUrl).toBeNull();
      expect((await me(token)).avatarUrl).toBeNull();
      expect(storage.objects.has(keyOf(uploaded.avatarUrl!))).toBe(false);
      // Removing again is harmless.
      await http()
        .delete('/users/me/avatar')
        .set('Authorization', `Bearer ${token}`)
        .expect(200);
    });

    it('only ever changes the signed-in user', async () => {
      const owner = await signIn();
      const other = await signIn();
      const uploaded = (await putAvatar(owner.token).expect(200))
        .body as UserBody;

      await http()
        .delete('/users/me/avatar')
        .set('Authorization', `Bearer ${other.token}`)
        .expect(200);

      expect((await me(owner.token)).avatarUrl).toBe(uploaded.avatarUrl);
    });

    it('rejects a missing, unsupported or oversized file and keeps the photo', async () => {
      const { token } = await signIn();
      const uploaded = (await putAvatar(token).expect(200)).body as UserBody;

      const missing = await http()
        .put('/users/me/avatar')
        .set('Authorization', `Bearer ${token}`)
        .expect(400);
      const unsupported = await putAvatar(token, Buffer.from('not a photo'));
      const tooLarge = await putAvatar(
        token,
        Buffer.alloc(MAX_PHOTO_BYTES + 1),
      );

      expect((missing.body as { code: string }).code).toBe('photo_missing');
      expect(unsupported.status).toBe(415);
      expect((unsupported.body as { code: string }).code).toBe(
        'photo_unsupported',
      );
      expect(tooLarge.status).toBe(413);
      expect((tooLarge.body as { code: string }).code).toBe('photo_too_large');
      expect((await me(token)).avatarUrl).toBe(uploaded.avatarUrl);
    });

    it('cannot be attached to a post', async () => {
      const { token, userId } = await signIn();
      await putAvatar(token).expect(200);
      const rows: { avatar_media_id: string }[] = await dataSource.query(
        'SELECT avatar_media_id FROM users WHERE id = $1',
        [userId],
      );

      const response = await http()
        .post('/posts')
        .set('Authorization', `Bearer ${token}`)
        .send({
          type: 'photo',
          mediaId: rows[0].avatar_media_id,
          visibility: 'public',
          commentsEnabled: true,
        });

      expect(response.status).toBeGreaterThanOrEqual(400);
      expect(response.status).toBeLessThan(500);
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
        avatarUrl: null,
        district: null,
        stats: { engagementScore: 0, postCount: 0, networkCount: 0 },
      });
      // The phone number and account type are private.
      expect(JSON.stringify(response.body)).not.toContain('+90');
    });

    it('includes the district, also for a viewer in another one', async () => {
      const [first, second] = (await dataSource.query(
        'SELECT id, name FROM districts WHERE province_code = $1 ORDER BY id',
        [FIXTURE_PROVINCE],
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
