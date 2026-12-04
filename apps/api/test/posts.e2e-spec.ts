import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import sharp from 'sharp';
import request from 'supertest';
import { App } from 'supertest/types.js';
import { DataSource } from 'typeorm';
import { AppModule } from './../src/app.module.js';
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

interface MediaBody {
  id: string;
  url: string;
  width: number;
  height: number;
}

interface PostBody {
  id: string;
  type: string;
  text: string | null;
  media: MediaBody[];
  place: { id: string; name: string } | null;
  district: { id: number; name: string };
  visibility: string;
  commentsEnabled: boolean;
  createdAt: string;
  author: {
    id: string;
    username: string;
    displayName: string | null;
    avatarUrl: string | null;
  };
}

interface PageBody {
  items: PostBody[];
  nextCursor: string | null;
}

interface Account {
  token: string;
  userId: string;
  username: string;
}

// Fixture districts under a province code that does not exist, away from
// real districts and from the fixtures of the other e2e suites.
const FIXTURE_PROVINCE = 9997;
const square = (west: number, south: number, size: number) => ({
  type: 'Polygon',
  coordinates: [
    [
      [west, south],
      [west + size, south],
      [west + size, south + size],
      [west, south + size],
      [west, south],
    ],
  ],
});

describe('Posts (e2e)', () => {
  let app: INestApplication<App>;
  let dataSource: DataSource;
  const sms = new CapturingSmsSender();
  const storage = new InMemoryMediaStorage();
  const usedPhones: string[] = [];
  let home: number;
  let elsewhere: number;
  let jpeg: Buffer;

  const http = () => request(app.getHttpServer());
  const bearer = (token: string) => `Bearer ${token}`;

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
    const body = response.body as {
      accessToken: string;
      user: { id: string };
    };
    return { token: body.accessToken, userId: body.user.id };
  }

  const setDistrict = (token: string, districtId: number) =>
    http()
      .put('/users/me/district')
      .set('Authorization', bearer(token))
      .send({ districtId })
      .expect(200);

  /** A signed-in user with a profile, living in `districtId`. */
  async function account(districtId: number = home): Promise<Account> {
    const { token, userId } = await signIn();
    const username = `e2e_${Math.random().toString(36).slice(2, 12)}`;
    await http()
      .patch('/users/me')
      .set('Authorization', bearer(token))
      .send({ username, displayName: 'E2E User' })
      .expect(200);
    await setDistrict(token, districtId);
    return { token, userId, username };
  }

  const upload = (token: string, file: Buffer = jpeg, name = 'photo.jpg') =>
    http()
      .post('/media/photos')
      .set('Authorization', bearer(token))
      .attach('file', file, name);

  async function uploaded(token: string): Promise<MediaBody> {
    const response = await upload(token).expect(201);
    return response.body as MediaBody;
  }

  it("carries the author's profile photo", async () => {
    const author = await account();
    const avatar = await http()
      .put('/users/me/avatar')
      .set('Authorization', bearer(author.token))
      .attach('file', jpeg, 'avatar.jpg')
      .expect(200);
    const post = await textPost(author.token);

    const response = await http()
      .get(`/posts/${post.id}`)
      .set('Authorization', bearer(author.token))
      .expect(200);

    const { avatarUrl } = avatar.body as { avatarUrl: string };
    expect(avatarUrl).toMatch(/avatars\//);
    expect((response.body as PostBody).author.avatarUrl).toBe(avatarUrl);
  });

  const createPost = (token: string, body: object) =>
    http().post('/posts').set('Authorization', bearer(token)).send(body);

  async function textPost(
    token: string,
    extra: object = {},
  ): Promise<PostBody> {
    const response = await createPost(token, {
      type: 'text',
      text: 'Merhaba Mecraa',
      visibility: 'public',
      ...extra,
    }).expect(201);
    return response.body as PostBody;
  }

  const listPosts = (token: string, username: string, query: object = {}) =>
    http()
      .get(`/users/by-username/${username}/posts`)
      .query(query)
      .set('Authorization', bearer(token));

  const getPost = (token: string, id: string) =>
    http().get(`/posts/${id}`).set('Authorization', bearer(token));

  const searchPlaces = (token: string, query?: string) =>
    http()
      .get('/places')
      .query(query === undefined ? {} : { query })
      .set('Authorization', bearer(token));

  async function postCount(token: string): Promise<number> {
    const response = await http()
      .get('/users/me')
      .set('Authorization', bearer(token))
      .expect(200);
    return (response.body as { stats: { postCount: number } }).stats.postCount;
  }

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
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    await app.init();
    dataSource = app.get(DataSource);

    await importDistricts(dataSource, {
      features: ['Ardıç', 'Böğürtlen'].map((name, index) => ({
        properties: {
          name,
          provinceCode: FIXTURE_PROVINCE,
          provinceName: 'E2E Posts',
        },
        geometry: square(2 + index * 0.1, 0, 0.1),
      })),
    });
    const rows: { id: number }[] = await dataSource.query(
      'SELECT id FROM districts WHERE province_code = $1 ORDER BY name',
      [FIXTURE_PROVINCE],
    );
    [home, elsewhere] = rows.map((row) => row.id);

    jpeg = await sharp({
      create: { width: 320, height: 240, channels: 3, background: '#2a7f8f' },
    })
      .withExif({
        IFD3: { GPSLatitudeRef: 'N', GPSLatitude: '40/1 59/1 0/1' },
      })
      .jpeg()
      .toBuffer();
  });

  afterAll(async () => {
    // Posts and media go with their users; post_media goes with the posts.
    await dataSource.query(
      `DELETE FROM posts WHERE author_id IN
         (SELECT id FROM users WHERE phone = ANY($1))`,
      [usedPhones],
    );
    await dataSource.query('DELETE FROM users WHERE phone = ANY($1)', [
      usedPhones,
    ]);
    await dataSource.query(
      `DELETE FROM places WHERE district_id IN
         (SELECT id FROM districts WHERE province_code = $1)`,
      [FIXTURE_PROVINCE],
    );
    await dataSource.query('DELETE FROM districts WHERE province_code = $1', [
      FIXTURE_PROVINCE,
    ]);
    await app.close();
  });

  describe('POST /media/photos', () => {
    it('requires a session', async () => {
      await http()
        .post('/media/photos')
        .attach('file', jpeg, 'a.jpg')
        .expect(401);
    });

    it('stores the photo without its EXIF data', async () => {
      const { token } = await account();

      const media = await uploaded(token);

      expect(media).toMatchObject({ width: 320, height: 240 });
      expect(media).toMatchObject({
        kind: 'photo',
        status: 'ready',
        posterUrl: null,
        durationMs: null,
      });
      expect(Object.keys(media).sort()).toEqual([
        'durationMs',
        'height',
        'id',
        'kind',
        'posterUrl',
        'status',
        'url',
        'width',
      ]);
      const key = media.url.replace('memory://media/', '');
      const stored = storage.objects.get(key);
      expect(stored).toBeDefined();
      const metadata = await sharp(stored!.body).metadata();
      expect(metadata.exif).toBeUndefined();
      expect(metadata.format).toBe('jpeg');
    });

    it('rejects a request without a file', async () => {
      const { token } = await account();

      const response = await http()
        .post('/media/photos')
        .set('Authorization', bearer(token))
        .field('note', 'no file here')
        .expect(400);

      expect(response.body).toMatchObject({ code: 'photo_missing' });
    });

    it('rejects files that are not photos, whatever their name', async () => {
      const { token } = await account();

      const response = await upload(
        token,
        Buffer.from('%PDF-1.7 not a photo'),
        'holiday.jpg',
      ).expect(415);

      expect(response.body).toMatchObject({ code: 'photo_unsupported' });
    });

    it('rejects photos over the size limit', async () => {
      const { token } = await account();

      const response = await upload(
        token,
        Buffer.alloc(MAX_PHOTO_BYTES + 1),
      ).expect(413);

      expect(response.body).toMatchObject({ code: 'photo_too_large' });
    });
  });

  describe('POST /posts', () => {
    it('requires a session', async () => {
      await http()
        .post('/posts')
        .send({ type: 'text', text: 'x', visibility: 'public' })
        .expect(401);
    });

    it('creates a text post in the author’s district', async () => {
      const author = await account();

      const post = await textPost(author.token, { text: '  Günün notu  ' });

      expect(post).toMatchObject({
        type: 'text',
        text: 'Günün notu',
        media: [],
        place: null,
        district: { id: home, name: 'Ardıç' },
        visibility: 'public',
        commentsEnabled: true,
        author: {
          id: author.userId,
          username: author.username,
          displayName: 'E2E User',
          avatarUrl: null,
        },
      });
      expect(Number.isNaN(Date.parse(post.createdAt))).toBe(false);
    });

    it('takes the district from the account, not from the request', async () => {
      const author = await account();

      await createPost(author.token, {
        type: 'text',
        text: 'x',
        visibility: 'public',
        districtId: elsewhere,
      }).expect(400);

      // The post follows the account when the user moves.
      await setDistrict(author.token, elsewhere);
      const post = await textPost(author.token);
      expect(post.district.id).toBe(elsewhere);
    });

    it('refuses users whose district is not known', async () => {
      const { token } = await signIn();
      await http()
        .patch('/users/me')
        .set('Authorization', bearer(token))
        .send({
          username: `e2e_${Math.random().toString(36).slice(2, 12)}`,
          displayName: 'No District',
        })
        .expect(200);

      const response = await createPost(token, {
        type: 'text',
        text: 'x',
        visibility: 'public',
      }).expect(409);

      expect(response.body).toMatchObject({ code: 'district_required' });
    });

    it('refuses users who have not set up a profile', async () => {
      const { token } = await signIn();
      await setDistrict(token, home);

      const response = await createPost(token, {
        type: 'text',
        text: 'x',
        visibility: 'public',
      }).expect(409);

      expect(response.body).toMatchObject({ code: 'profile_required' });
    });

    it('creates a photo post with a caption', async () => {
      const author = await account();
      const media = await uploaded(author.token);

      const response = await createPost(author.token, {
        type: 'photo',
        mediaId: media.id,
        text: 'Pazar sabahı #kahvekeyfi',
        visibility: 'network',
        commentsEnabled: false,
      }).expect(201);

      expect(response.body).toMatchObject({
        type: 'photo',
        text: 'Pazar sabahı #kahvekeyfi',
        media: [media],
        visibility: 'network',
        commentsEnabled: false,
      });
    });

    it('allows a photo post without a caption', async () => {
      const author = await account();
      const media = await uploaded(author.token);

      const response = await createPost(author.token, {
        type: 'photo',
        mediaId: media.id,
        text: '   ',
        visibility: 'public',
      }).expect(201);

      expect((response.body as PostBody).text).toBeNull();
    });

    it.each([
      ['a text post without text', { type: 'text', visibility: 'public' }],
      [
        'a text post with only spaces',
        { type: 'text', text: '   ', visibility: 'public' },
      ],
      [
        'a text post over 280 characters',
        { type: 'text', text: 'a'.repeat(281), visibility: 'public' },
      ],
      ['a photo post without a photo', { type: 'photo', visibility: 'public' }],
      [
        'a caption over 2200 characters',
        { type: 'text', text: 'a'.repeat(2201), visibility: 'public' },
      ],
      ['an unknown type', { type: 'video', text: 'x', visibility: 'public' }],
      ['an unknown visibility', { type: 'text', text: 'x', visibility: 'all' }],
      ['a missing visibility', { type: 'text', text: 'x' }],
    ])('rejects %s', async (_, body) => {
      const { token } = await account();

      await createPost(token, body).expect(400);
    });

    it('accepts a text post of exactly 280 characters', async () => {
      const { token } = await account();

      await createPost(token, {
        type: 'text',
        text: 'ş'.repeat(280),
        visibility: 'public',
      }).expect(201);
    });

    it('rejects media on a text post', async () => {
      const author = await account();
      const media = await uploaded(author.token);

      const response = await createPost(author.token, {
        type: 'text',
        text: 'x',
        mediaId: media.id,
        visibility: 'public',
      }).expect(400);

      expect(response.body).toMatchObject({ code: 'post_input_invalid' });
    });

    it('rejects a photo uploaded by someone else', async () => {
      const owner = await account();
      const other = await account();
      const media = await uploaded(owner.token);

      const response = await createPost(other.token, {
        type: 'photo',
        mediaId: media.id,
        visibility: 'public',
      }).expect(400);

      expect(response.body).toMatchObject({ code: 'media_invalid' });
    });

    it('rejects a photo that is already part of a post', async () => {
      const author = await account();
      const media = await uploaded(author.token);
      const body = { type: 'photo', mediaId: media.id, visibility: 'public' };
      await createPost(author.token, body).expect(201);

      const response = await createPost(author.token, body).expect(400);

      expect(response.body).toMatchObject({ code: 'media_invalid' });
      expect(await postCount(author.token)).toBe(1);
    });

    it('attaches a photo to one post when two requests race', async () => {
      const author = await account();
      const media = await uploaded(author.token);
      const body = { type: 'photo', mediaId: media.id, visibility: 'public' };

      const statuses = (
        await Promise.all([
          createPost(author.token, body),
          createPost(author.token, body),
        ])
      ).map((response) => response.status);

      expect(statuses.sort((a, b) => a - b)).toEqual([201, 400]);
      expect(await postCount(author.token)).toBe(1);
    });

    it('rejects a photo that does not exist', async () => {
      const { token } = await account();

      const response = await createPost(token, {
        type: 'photo',
        mediaId: '00000000-0000-4000-8000-000000000000',
        visibility: 'public',
      }).expect(400);

      expect(response.body).toMatchObject({ code: 'media_invalid' });
    });

    it('counts the author’s posts', async () => {
      const author = await account();
      const viewer = await account();
      expect(await postCount(author.token)).toBe(0);

      await textPost(author.token);
      await textPost(author.token, { visibility: 'network' });

      expect(await postCount(author.token)).toBe(2);
      const profile = await http()
        .get(`/users/by-username/${author.username}`)
        .set('Authorization', bearer(viewer.token))
        .expect(200);
      expect(
        (profile.body as { stats: { postCount: number } }).stats.postCount,
      ).toBe(2);
    });
  });

  describe('places', () => {
    it('creates a place by name in the author’s district', async () => {
      const author = await account();

      const post = await textPost(author.token, {
        placeName: '  Montag   Coffee ',
      });

      expect(post.place?.name).toBe('Montag Coffee');
      const found = await searchPlaces(author.token, 'montag').expect(200);
      expect(found.body).toContainEqual(post.place);
    });

    it('reuses a place whose name differs only in case and spacing', async () => {
      const first = await account();
      const second = await account();

      const a = await textPost(first.token, { placeName: 'Işık Kafe' });
      const b = await textPost(second.token, { placeName: 'IŞIK  KAFE' });

      expect(b.place).toEqual(a.place);
    });

    it('creates one place when two users add the same name at once', async () => {
      const first = await account();
      const second = await account();
      const body = {
        type: 'text',
        text: 'x',
        visibility: 'public',
        placeName: 'Eşzamanlı Fırın',
      };

      const [a, b] = await Promise.all([
        createPost(first.token, body).expect(201),
        createPost(second.token, body).expect(201),
      ]);

      expect((a.body as PostBody).place).toEqual((b.body as PostBody).place);
    });

    it('keeps places of different districts apart', async () => {
      const here = await account(home);
      const there = await account(elsewhere);

      const a = await textPost(here.token, { placeName: 'Sahil Parkı' });
      const b = await textPost(there.token, { placeName: 'Sahil Parkı' });

      expect(a.place?.id).not.toBe(b.place?.id);
      const visibleHere = await searchPlaces(here.token, 'sahil').expect(200);
      const ids = (visibleHere.body as { id: string }[]).map((p) => p.id);
      expect(ids).toContain(a.place?.id);
      expect(ids).not.toContain(b.place?.id);
    });

    it('accepts an existing place of the district by id', async () => {
      const first = await account();
      const second = await account();
      const { place } = await textPost(first.token, { placeName: 'Çay Evi' });

      const post = await textPost(second.token, { placeId: place?.id });

      expect(post.place).toEqual(place);
    });

    it('rejects a place from another district', async () => {
      const there = await account(elsewhere);
      const here = await account(home);
      const { place } = await textPost(there.token, { placeName: 'Uzak Kafe' });

      const response = await createPost(here.token, {
        type: 'text',
        text: 'x',
        visibility: 'public',
        placeId: place?.id,
      }).expect(400);

      expect(response.body).toMatchObject({ code: 'place_outside_district' });
    });

    it('rejects an unknown place and ambiguous place input', async () => {
      const { token } = await account();
      const base = { type: 'text', text: 'x', visibility: 'public' };
      const unknown = '00000000-0000-4000-8000-000000000000';

      const missing = await createPost(token, {
        ...base,
        placeId: unknown,
      }).expect(404);
      expect(missing.body).toMatchObject({ code: 'place_not_found' });

      await createPost(token, {
        ...base,
        placeId: unknown,
        placeName: 'İkisi Birden',
      }).expect(400);
      await createPost(token, { ...base, placeName: 'a' }).expect(400);
      await createPost(token, { ...base, placeName: 'a'.repeat(81) }).expect(
        400,
      );
    });

    it('lists matches that start with the query first', async () => {
      const { token } = await account();
      await textPost(token, { placeName: 'Büyük Zeytin Lokantası' });
      await textPost(token, { placeName: 'Zeytin Dalı' });

      const response = await searchPlaces(token, 'ZEYTİN').expect(200);

      const names = (response.body as { name: string }[]).map((p) => p.name);
      expect(names).toEqual(['Zeytin Dalı', 'Büyük Zeytin Lokantası']);
    });

    it('treats the query as text, not as a pattern', async () => {
      const { token } = await account();
      await textPost(token, { placeName: 'Yüzde Yüz Kafe' });

      const response = await searchPlaces(token, '%').expect(200);

      expect(response.body).toEqual([]);
    });

    it('needs a session and a district', async () => {
      await http().get('/places').expect(401);

      const { token } = await signIn();
      const response = await searchPlaces(token).expect(409);
      expect(response.body).toMatchObject({ code: 'district_required' });
    });
  });

  describe('visibility', () => {
    it('shows network posts to their author only', async () => {
      const author = await account();
      const viewer = await account();
      const open = await textPost(author.token, { text: 'herkese' });
      const closed = await textPost(author.token, {
        text: 'networke',
        visibility: 'network',
      });

      const own = await listPosts(author.token, author.username).expect(200);
      expect((own.body as PageBody).items.map((p) => p.id)).toEqual([
        closed.id,
        open.id,
      ]);

      const seen = await listPosts(viewer.token, author.username).expect(200);
      expect((seen.body as PageBody).items.map((p) => p.id)).toEqual([open.id]);

      await getPost(author.token, closed.id).expect(200);
      await getPost(viewer.token, open.id).expect(200);
      const hidden = await getPost(viewer.token, closed.id).expect(404);
      expect(hidden.body).toMatchObject({ code: 'post_not_found' });
    });

    it('shows public posts to viewers in other districts', async () => {
      const author = await account(home);
      const viewer = await account(elsewhere);
      const post = await textPost(author.token);

      const response = await getPost(viewer.token, post.id).expect(200);

      expect(response.body).toEqual(post);
    });

    it('hides the posts of suspended accounts', async () => {
      const author = await account();
      const viewer = await account();
      const post = await textPost(author.token);
      await dataSource.query(
        "UPDATE users SET status = 'suspended' WHERE id = $1",
        [author.userId],
      );

      await getPost(viewer.token, post.id).expect(404);
      const list = await listPosts(viewer.token, author.username).expect(404);
      expect(list.body).toMatchObject({ code: 'user_not_found' });
    });

    it('answers 404 for unknown and malformed post ids', async () => {
      const { token } = await account();

      await getPost(token, '00000000-0000-4000-8000-000000000000').expect(404);
      const response = await getPost(token, 'not-a-uuid').expect(404);
      expect(response.body).toMatchObject({ code: 'post_not_found' });
    });

    it('requires a session', async () => {
      await http()
        .get('/posts/00000000-0000-4000-8000-000000000000')
        .expect(401);
      await http().get('/users/by-username/someone/posts').expect(401);
    });
  });

  describe('GET /users/by-username/:username/posts', () => {
    it('pages through posts, newest first, without gaps or repeats', async () => {
      const author = await account();
      const created: string[] = [];
      for (let index = 0; index < 5; index += 1) {
        created.push(
          (await textPost(author.token, { text: `no ${index}` })).id,
        );
      }
      // Posts sharing a timestamp must still page correctly.
      await dataSource.query(
        'UPDATE posts SET created_at = $1 WHERE id = ANY($2)',
        [new Date('2026-01-01T10:00:00.123Z'), created.slice(1, 4)],
      );

      const seen: string[] = [];
      let cursor: string | null | undefined;
      let pages = 0;
      do {
        const response = await listPosts(author.token, author.username, {
          limit: 2,
          ...(cursor ? { cursor } : {}),
        }).expect(200);
        const page = response.body as PageBody;
        expect(page.items.length).toBeLessThanOrEqual(2);
        seen.push(...page.items.map((post) => post.id));
        cursor = page.nextCursor;
        pages += 1;
      } while (cursor && pages < 10);

      expect(pages).toBe(3);
      expect([...seen].sort()).toEqual([...created].sort());
      expect(new Set(seen).size).toBe(5);
      // The two posts that kept their real time are the newest.
      expect(seen.slice(0, 2)).toEqual([created[4], created[0]]);
    });

    it('returns an empty page for a user without posts', async () => {
      const author = await account();

      const response = await listPosts(author.token, author.username).expect(
        200,
      );

      expect(response.body).toEqual({ items: [], nextCursor: null });
    });

    it('rejects a broken cursor and an out-of-range limit', async () => {
      const author = await account();

      const response = await listPosts(author.token, author.username, {
        cursor: 'garbage',
      }).expect(400);
      expect(response.body).toMatchObject({ code: 'post_input_invalid' });
      await listPosts(author.token, author.username, { limit: 51 }).expect(400);
      await listPosts(author.token, author.username, { limit: 0 }).expect(400);
    });

    it('answers 404 for an unknown user', async () => {
      const { token } = await account();

      const response = await listPosts(token, 'no_such_user_e2e').expect(404);

      expect(response.body).toMatchObject({ code: 'user_not_found' });
    });
  });
});
