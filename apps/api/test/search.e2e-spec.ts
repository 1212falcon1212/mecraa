import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types.js';
import { DataSource } from 'typeorm';
import { AppModule } from './../src/app.module.js';
import { configureApp } from './../src/app.setup.js';
import { SmsSender } from './../src/auth/sms/sms-sender.js';
import { importDistricts } from './../src/geo/district-import.js';
import {
  InMemoryMediaStorage,
  MediaStorage,
} from './../src/media/storage/media-storage.js';
import { PlacesService } from './../src/posts/places.service.js';
import { PostsService } from './../src/posts/posts.service.js';
import { SearchIndexService } from './../src/search/search-index.service.js';
import { UsersService } from './../src/users/users.service.js';

class CapturingSmsSender extends SmsSender {
  readonly codes = new Map<string, string>();

  send(phone: string, message: string): Promise<void> {
    this.codes.set(phone, /\d{6}/.exec(message)?.[0] ?? '');
    return Promise.resolve();
  }
}

interface Account {
  token: string;
  userId: string;
  username: string;
}

interface Group<T> {
  items: T[];
  total: number;
  nextCursor: string | null;
}

interface SearchBody {
  people: Group<{ id: string; username: string }> | null;
  places: Group<{
    id: string;
    name: string;
    district: { id: number };
    postCount: number;
  }> | null;
  posts: Group<{ id: string; text: string | null }> | null;
}

interface PostBody {
  id: string;
  place: { id: string; name: string } | null;
}

// Fixture districts under a province code that does not exist, away from
// real districts and from the fixtures of the other e2e suites.
const FIXTURE_PROVINCE = 9991;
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

describe('Search (e2e)', () => {
  let app: INestApplication<App>;
  let dataSource: DataSource;
  let index: SearchIndexService;
  const sms = new CapturingSmsSender();
  const usedPhones: string[] = [];
  let home: number;
  let elsewhere: number;

  const http = () => request(app.getHttpServer());
  const bearer = (token: string) => `Bearer ${token}`;

  /** A word no other test and no development data contains. */
  const word = () => `q${Math.random().toString(36).slice(2, 12)}`;

  async function signIn(): Promise<{ token: string; userId: string }> {
    const subscriber = Math.floor(Math.random() * 1e7)
      .toString()
      .padStart(7, '0');
    const phone = `+90509${subscriber}`;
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

  const setDistrict = (who: { token: string }, districtId: number) =>
    http()
      .put('/users/me/district')
      .set('Authorization', bearer(who.token))
      .send({ districtId })
      .expect(200);

  /** A signed-in user with a profile, living in `districtId`. */
  async function account(
    districtId: number | null = home,
    displayName = 'E2E User',
  ): Promise<Account> {
    const { token, userId } = await signIn();
    const username = `e2e_${Math.random().toString(36).slice(2, 12)}`;
    await http()
      .patch('/users/me')
      .set('Authorization', bearer(token))
      .send({ username, displayName })
      .expect(200);
    if (districtId !== null) {
      await setDistrict({ token }, districtId);
    }
    return { token, userId, username };
  }

  async function share(who: Account, body: object = {}): Promise<PostBody> {
    const response = await http()
      .post('/posts')
      .set('Authorization', bearer(who.token))
      .send({ type: 'text', text: 'Merhaba', visibility: 'public', ...body })
      .expect(201);
    return response.body as PostBody;
  }

  async function connect(a: Account, b: Account): Promise<void> {
    for (const [from, to] of [
      [a, b],
      [b, a],
    ]) {
      await http()
        .post('/network/requests')
        .set('Authorization', bearer(from.token))
        .send({ userId: to.userId })
        .expect(200);
    }
  }

  const block = (who: Account, other: Account) =>
    http()
      .put(`/network/blocks/${other.userId}`)
      .set('Authorization', bearer(who.token))
      .expect(204);

  const get = (who: { token: string }, path: string, query: object = {}) =>
    http().get(path).query(query).set('Authorization', bearer(who.token));

  /** Searches once Meilisearch has taken in everything written so far. */
  async function search(
    who: { token: string },
    q: string,
    query: object = {},
  ): Promise<SearchBody> {
    await index.flush();
    const response = await get(who, '/search', { q, ...query }).expect(200);
    return response.body as SearchBody;
  }

  beforeAll(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    })
      .overrideProvider(SmsSender)
      .useValue(sms)
      .overrideProvider(MediaStorage)
      .useValue(new InMemoryMediaStorage())
      .compile();

    app = moduleFixture.createNestApplication();
    configureApp(app);
    await app.init();
    dataSource = app.get(DataSource);
    index = app.get(SearchIndexService);

    await importDistricts(dataSource, {
      features: ['Ahlat', 'Biberiye'].map((name, index) => ({
        properties: {
          name,
          provinceCode: FIXTURE_PROVINCE,
          provinceName: 'E2E Search',
        },
        geometry: square(8 + index * 0.1, 0, 0.1),
      })),
    });
    const rows: { id: number }[] = await dataSource.query(
      'SELECT id FROM districts WHERE province_code = $1 ORDER BY name',
      [FIXTURE_PROVINCE],
    );
    [home, elsewhere] = rows.map((row) => row.id);
  });

  afterAll(async () => {
    const ids = async (sql: string, parameters: unknown[]) =>
      ((await dataSource.query(sql, parameters)) as { id: string }[]).map(
        (row) => row.id,
      );
    const users = await ids('SELECT id FROM users WHERE phone = ANY($1)', [
      usedPhones,
    ]);
    const posts = await ids('SELECT id FROM posts WHERE author_id = ANY($1)', [
      users,
    ]);
    const places = await ids(
      `SELECT id FROM places WHERE district_id IN
         (SELECT id FROM districts WHERE province_code = $1)`,
      [FIXTURE_PROVINCE],
    );
    index.remove('people', users);
    index.remove('posts', posts);
    index.remove('places', places);
    await index.flush();

    await dataSource.query('DELETE FROM posts WHERE author_id = ANY($1)', [
      users,
    ]);
    await dataSource.query('DELETE FROM users WHERE id = ANY($1)', [users]);
    await dataSource.query('DELETE FROM places WHERE id = ANY($1)', [places]);
    await dataSource.query('DELETE FROM districts WHERE province_code = $1', [
      FIXTURE_PROVINCE,
    ]);
    await app.close();
  });

  describe('GET /search', () => {
    it('requires a session', async () => {
      await http().get('/search').query({ q: 'kahve' }).expect(401);
    });

    it('rejects an empty or oversized query and an unknown type', async () => {
      const viewer = await account();

      for (const query of [
        {},
        { q: '   ' },
        { q: 'a'.repeat(81) },
        { q: 'kahve', type: 'stories' },
        { q: 'kahve', cursor: 'abc' },
        // The overview has no further pages.
        { q: 'kahve', cursor: '20' },
      ]) {
        await get(viewer, '/search', query).expect(400);
      }
    });

    it('needs to know the district', async () => {
      const viewer = await account(null);

      const response = await get(viewer, '/search', { q: 'kahve' }).expect(409);

      expect((response.body as { code: string }).code).toBe(
        'district_required',
      );
    });

    it('returns only the group that was asked for', async () => {
      const viewer = await account();

      const all = await search(viewer, word());
      expect(all).toEqual({
        people: { items: [], total: 0, nextCursor: null },
        places: { items: [], total: 0, nextCursor: null },
        posts: { items: [], total: 0, nextCursor: null },
      });

      const people = await search(viewer, word(), { type: 'people' });
      expect(people.people).not.toBeNull();
      expect(people.places).toBeNull();
      expect(people.posts).toBeNull();
    });
  });

  describe('people', () => {
    it('are found by display name and by username, in the district', async () => {
      const name = word();
      const viewer = await account();
      const neighbour = await account(home, `Defne ${name}`);
      const stranger = await account(elsewhere, `Deniz ${name}`);

      const byName = await search(viewer, name);
      expect(byName.people?.items.map((person) => person.id)).toEqual([
        neighbour.userId,
      ]);
      expect(byName.people?.total).toBe(1);

      // Other names share the "e2e" part; the exact one comes first.
      const byUsername = await search(viewer, neighbour.username, {
        type: 'people',
      });
      expect(byUsername.people?.items[0]?.id).toBe(neighbour.userId);

      // The same name is found by the people of the other district.
      const there = await search(stranger, name);
      expect(there.people?.items).toEqual([]);
      const visitor = await account(elsewhere);
      const found = await search(visitor, name);
      expect(found.people?.items.map((person) => person.id)).toEqual([
        stranger.userId,
      ]);
    });

    it('never include the one who searches', async () => {
      const name = word();
      const viewer = await account(home, `Kendim ${name}`);

      const result = await search(viewer, name);

      expect(result.people?.items).toEqual([]);
    });

    it('forgive a typing mistake', async () => {
      const viewer = await account();
      const target = await account(home, 'Zerdali Kumsal');

      const result = await search(viewer, 'zerdalu', { type: 'people' });

      expect(result.people?.items.map((person) => person.id)).toContain(
        target.userId,
      );
    });

    it('follow a changed name and a changed district', async () => {
      const first = word();
      const second = word();
      const viewer = await account();
      const mover = await account(home, `Ada ${first}`);

      await http()
        .patch('/users/me')
        .set('Authorization', bearer(mover.token))
        .send({ displayName: `Ada ${second}` })
        .expect(200);
      expect((await search(viewer, first)).people?.items).toEqual([]);
      expect((await search(viewer, second)).people?.items).toHaveLength(1);

      await setDistrict(mover, elsewhere);
      expect((await search(viewer, second)).people?.items).toEqual([]);
    });

    it('are hidden across a block, in both directions', async () => {
      const name = word();
      const viewer = await account(home, `Gören ${name}`);
      const other = await account(home, `Öteki ${name}`);
      expect((await search(viewer, name)).people?.items).toHaveLength(1);

      await block(other, viewer);

      expect((await search(viewer, name)).people?.items).toEqual([]);
      expect((await search(other, name)).people?.items).toEqual([]);
    });

    it('come in pages when one group is asked for', async () => {
      const name = word();
      const viewer = await account();
      for (let count = 0; count < 22; count++) {
        await account(home, `Kalabalık ${name}`);
      }

      const overview = await search(viewer, name);
      expect(overview.people?.items).toHaveLength(3);
      expect(overview.people?.total).toBe(22);

      const first = await search(viewer, name, { type: 'people' });
      expect(first.people?.items).toHaveLength(20);
      expect(first.people?.nextCursor).toBe('20');
      const second = await search(viewer, name, {
        type: 'people',
        cursor: first.people?.nextCursor,
      });
      expect(second.people?.items).toHaveLength(2);
      expect(second.people?.nextCursor).toBeNull();
      const ids = [
        ...(first.people?.items ?? []),
        ...(second.people?.items ?? []),
      ].map((person) => person.id);
      expect(new Set(ids).size).toBe(22);
    });
  });

  describe('places', () => {
    it('are found in the district with their public post count', async () => {
      const name = word();
      const author = await account();
      const friend = await account();
      const visitor = await account(elsewhere);
      const first = await share(author, { placeName: `Kahveci ${name}` });
      await share(author, { placeId: first.place?.id, visibility: 'network' });
      await share(friend, { placeId: first.place?.id });

      const result = await search(friend, name);

      expect(result.places?.items).toEqual([
        {
          id: first.place?.id,
          name: `Kahveci ${name}`,
          district: expect.objectContaining({ id: home }) as unknown,
          postCount: 2,
        },
      ]);
      expect((await search(visitor, name)).places?.items).toEqual([]);
    });
  });

  describe('posts', () => {
    it('are found by their text and by their place, in the district', async () => {
      const text = word();
      const place = word();
      const author = await account();
      const viewer = await account();
      const visitor = await account(elsewhere);
      const byText = await share(author, { text: `Sahilde ${text} vardı` });
      const byPlace = await share(author, { placeName: `Fırın ${place}` });

      expect(
        (await search(viewer, text)).posts?.items.map((p) => p.id),
      ).toEqual([byText.id]);
      expect(
        (await search(viewer, place, { type: 'posts' })).posts?.items.map(
          (p) => p.id,
        ),
      ).toEqual([byPlace.id]);
      expect((await search(visitor, text)).posts?.items).toEqual([]);
    });

    it('for connections only are found by connections and the author', async () => {
      const text = word();
      const author = await account();
      const friend = await account();
      const stranger = await account();
      const post = await share(author, {
        text: `Yalnızca ${text}`,
        visibility: 'network',
      });
      await connect(author, friend);

      const ids = async (who: Account) =>
        (await search(who, text)).posts?.items.map((item) => item.id);
      expect(await ids(friend)).toEqual([post.id]);
      expect(await ids(author)).toEqual([post.id]);
      expect(await ids(stranger)).toEqual([]);

      // The connection ends, and so does the view.
      await http()
        .delete(`/network/connections/${author.userId}`)
        .set('Authorization', bearer(friend.token))
        .expect(204);
      expect(await ids(friend)).toEqual([]);
    });

    it('are hidden across a block, in both directions', async () => {
      const text = word();
      const author = await account();
      const viewer = await account();
      await share(author, { text: `Engelli ${text}` });
      await share(viewer, { text: `Engelleyen ${text}` });
      expect((await search(viewer, text)).posts?.items).toHaveLength(2);

      await block(viewer, author);

      expect((await search(viewer, text)).posts?.items).toHaveLength(1);
      expect((await search(author, text)).posts?.items).toHaveLength(1);
    });

    it('that the index still holds but the database lost are left out', async () => {
      const text = word();
      const author = await account();
      const post = await share(author, { text: `Silinen ${text}` });
      await dataSource.query('DELETE FROM posts WHERE id = $1', [post.id]);

      const result = await search(author, text);

      expect(result.posts?.items).toEqual([]);
    });
  });

  describe('reindexing', () => {
    it('puts back what the indexes lost', async () => {
      const name = word();
      const viewer = await account();
      const author = await account(home, `Kayıp ${name}`);
      const post = await share(author, {
        text: `Yazı ${name}`,
        placeName: `Mekan ${name}`,
      });
      index.remove('people', [author.userId]);
      index.remove('posts', [post.id]);
      index.remove('places', [post.place?.id ?? '']);
      const lost = await search(viewer, name);
      expect(lost.people?.items).toEqual([]);
      expect(lost.places?.items).toEqual([]);
      expect(lost.posts?.items).toEqual([]);

      await app.get(UsersService).reindexSearch();
      await app.get(PlacesService).reindexSearch();
      await app.get(PostsService).reindexSearch();

      const found = await search(viewer, name);
      expect(found.people?.items).toHaveLength(1);
      expect(found.places?.items).toHaveLength(1);
      expect(found.posts?.items).toHaveLength(1);
    });
  });

  describe('GET /places/:id', () => {
    it('describes a place, wherever the reader is', async () => {
      const author = await account();
      const visitor = await account(elsewhere);
      const post = await share(author, { placeName: 'Çınaraltı' });

      const response = await get(visitor, `/places/${post.place?.id}`).expect(
        200,
      );

      expect(response.body).toEqual({
        id: post.place?.id,
        name: 'Çınaraltı',
        district: expect.objectContaining({ id: home }) as unknown,
        postCount: expect.any(Number) as unknown,
      });
    });

    it('answers 404 for a place that does not exist', async () => {
      const viewer = await account();
      const missing = '00000000-0000-4000-8000-000000000000';

      await get(viewer, `/places/${missing}`).expect(404);
      await get(viewer, `/places/${missing}/posts`).expect(404);
      await get(viewer, '/places/not-an-id/posts').expect(400);
    });
  });

  describe('GET /places/:id/posts', () => {
    it('lists what the reader may see, newest first, in pages', async () => {
      const name = `Meydan ${word()}`;
      const author = await account();
      const friend = await account();
      const stranger = await account();
      const blocked = await account();
      await connect(author, friend);
      const first = await share(author, { placeName: name });
      const placeId = first.place?.id;
      const hidden = await share(author, { placeId, visibility: 'network' });
      const last = await share(friend, { placeId });
      await block(author, blocked);

      const list = async (who: Account, query: object = {}) =>
        (await get(who, `/places/${placeId}/posts`, query).expect(200))
          .body as { items: { id: string }[]; nextCursor: string | null };

      expect((await list(friend)).items.map((post) => post.id)).toEqual([
        last.id,
        hidden.id,
        first.id,
      ]);
      expect((await list(stranger)).items.map((post) => post.id)).toEqual([
        last.id,
        first.id,
      ]);
      expect((await list(blocked)).items.map((post) => post.id)).toEqual([
        last.id,
      ]);

      const page = await list(friend, { limit: 2 });
      expect(page.items).toHaveLength(2);
      const rest = await list(friend, { limit: 2, cursor: page.nextCursor });
      expect(rest.items.map((post) => post.id)).toEqual([first.id]);
      expect(rest.nextCursor).toBeNull();
    });
  });
});
