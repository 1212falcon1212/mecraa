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

interface StoryBody {
  id: string;
  type: string;
  caption: string | null;
  media: { id: string; kind: string; url: string };
  place: { id: string; name: string } | null;
  district: { id: number; name: string };
  visibility: string;
  createdAt: string;
  expiresAt: string;
  author: { id: string; username: string };
  seenByMe: boolean;
  viewCount: number | null;
  archived: boolean;
}

interface MessageBody {
  id: string;
  conversationId: string;
  senderId: string;
  type: string;
  text: string | null;
  story: StoryBody | null;
}

interface ConversationBody {
  id: string;
  peer: { id: string };
  state: string;
  lastMessage: MessageBody | null;
}

interface ViewersBody {
  items: { user: { id: string; username: string }; viewedAt: string }[];
  nextCursor: string | null;
}

interface GroupBody {
  author: { id: string; username: string };
  connected: boolean;
  hasUnseen: boolean;
  stories: StoryBody[];
}

interface RailBody {
  mine: StoryBody[];
  groups: GroupBody[];
}

interface Account {
  token: string;
  userId: string;
  username: string;
}

// Fixture districts under a province code that does not exist, away from
// real districts and from the fixtures of the other e2e suites.
const FIXTURE_PROVINCE = 9992;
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

describe('Stories (e2e)', () => {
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
  const get = (who: Account, path: string) =>
    http().get(path).set('Authorization', bearer(who.token));
  const post = (who: Account, path: string, body: object = {}) =>
    http().post(path).set('Authorization', bearer(who.token)).send(body);
  const put = (who: Account, path: string) =>
    http().put(path).set('Authorization', bearer(who.token));
  const del = (who: Account, path: string) =>
    http().delete(path).set('Authorization', bearer(who.token));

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

  /** A signed-in user with a profile, living in `districtId`. */
  async function account(districtId: number | null = home): Promise<Account> {
    const { token, userId } = await signIn();
    const username = `e2e_${Math.random().toString(36).slice(2, 12)}`;
    await http()
      .patch('/users/me')
      .set('Authorization', bearer(token))
      .send({ username, displayName: 'E2E User' })
      .expect(200);
    if (districtId !== null) {
      await http()
        .put('/users/me/district')
        .set('Authorization', bearer(token))
        .send({ districtId })
        .expect(200);
    }
    return { token, userId, username };
  }

  async function photo(who: Account): Promise<string> {
    const response = await http()
      .post('/media/photos')
      .set('Authorization', bearer(who.token))
      .attach('file', jpeg, 'photo.jpg')
      .expect(201);
    return (response.body as { id: string }).id;
  }

  async function share(who: Account, fields: object = {}): Promise<StoryBody> {
    const response = await post(who, '/stories', {
      type: 'photo',
      mediaId: await photo(who),
      visibility: 'public',
      ...fields,
    }).expect(201);
    return response.body as StoryBody;
  }

  async function rail(who: Account): Promise<RailBody> {
    return (await get(who, '/stories/rail').expect(200)).body as RailBody;
  }

  /** The ids of the stories of `author` that `who` finds in their rail. */
  async function seenInRail(who: Account, author: Account): Promise<string[]> {
    const group = (await rail(who)).groups.find(
      (entry) => entry.author.id === author.userId,
    );
    return (group?.stories ?? []).map((story) => story.id);
  }

  async function connect(a: Account, b: Account): Promise<void> {
    await post(a, '/network/requests', { userId: b.userId }).expect(200);
    await post(b, '/network/requests', { userId: a.userId }).expect(200);
  }

  const age = (storyId: string, hours: number) =>
    dataSource.query(
      `UPDATE stories
          SET created_at = created_at - make_interval(hours => $2),
              expires_at = expires_at - make_interval(hours => $2)
        WHERE id = $1`,
      [storyId, hours],
    );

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

    await importDistricts(dataSource, {
      features: ['Ahlat', 'Böğürtlen'].map((name, index) => ({
        properties: {
          name,
          provinceCode: FIXTURE_PROVINCE,
          provinceName: 'E2E Stories',
        },
        geometry: square(6 + index * 0.1, 0, 0.1),
      })),
    });
    const rows: { id: number }[] = await dataSource.query(
      'SELECT id FROM districts WHERE province_code = $1 ORDER BY name',
      [FIXTURE_PROVINCE],
    );
    [home, elsewhere] = rows.map((row) => row.id);

    jpeg = await sharp({
      create: { width: 360, height: 640, channels: 3, background: '#2a7f8f' },
    })
      .jpeg()
      .toBuffer();
  });

  afterAll(async () => {
    // Stories, their views and media go with their users.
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

  describe('POST /stories', () => {
    it('requires a session', async () => {
      await http().post('/stories').send({}).expect(401);
      await http().get('/stories/rail').expect(401);
    });

    it('shares a photo story for 24 hours in the author’s district', async () => {
      const author = await account();

      const story = await share(author, {
        caption: '  Sahilde gün batımı  ',
        placeName: 'Moda Sahili',
      });

      expect(story).toMatchObject({
        type: 'photo',
        caption: 'Sahilde gün batımı',
        place: { name: 'Moda Sahili' },
        district: { id: home },
        visibility: 'public',
        author: { id: author.userId, username: author.username },
        seenByMe: true,
      });
      expect(story.media.url).toMatch(/photos\//);
      const lifetime =
        new Date(story.expiresAt).getTime() -
        new Date(story.createdAt).getTime();
      expect(Math.abs(lifetime - 24 * 60 * 60 * 1000)).toBeLessThan(5000);
      expect((await rail(author)).mine.map((mine) => mine.id)).toEqual([
        story.id,
      ]);
    });

    it('rejects incomplete and oversized input', async () => {
      const author = await account();
      const mediaId = await photo(author);
      const attempts = [
        { type: 'photo', visibility: 'public' },
        { type: 'text', mediaId, visibility: 'public' },
        { type: 'photo', mediaId },
        { type: 'photo', mediaId, visibility: 'everyone' },
        {
          type: 'photo',
          mediaId,
          visibility: 'public',
          caption: 'a'.repeat(281),
        },
        {
          type: 'photo',
          mediaId,
          visibility: 'public',
          placeName: 'Kordon',
          placeId: crypto.randomUUID(),
        },
      ];
      for (const body of attempts) {
        await post(author, '/stories', body).expect(400);
      }
      expect((await rail(author)).mine).toEqual([]);
    });

    it('refuses users without a profile or a district', async () => {
      const { token, userId } = await signIn();
      const bare: Account = { token, userId, username: '' };
      const noProfile = await post(bare, '/stories', {
        type: 'photo',
        mediaId: crypto.randomUUID(),
        visibility: 'public',
      }).expect(409);
      expect((noProfile.body as { code: string }).code).toBe(
        'profile_required',
      );

      const homeless = await account(null);
      const noDistrict = await post(homeless, '/stories', {
        type: 'photo',
        mediaId: await photo(homeless),
        visibility: 'public',
      }).expect(409);
      expect((noDistrict.body as { code: string }).code).toBe(
        'district_required',
      );
    });

    it('takes each photo once, and only from its owner', async () => {
      const [author, other] = await Promise.all([account(), account()]);
      const body = (mediaId: string, type = 'photo') => ({
        type,
        mediaId,
        visibility: 'public',
      });
      const invalid = async (who: Account, payload: object) => {
        const response = await post(who, '/stories', payload).expect(400);
        expect((response.body as { code: string }).code).toBe('media_invalid');
      };

      await invalid(author, body(await photo(other)));
      await invalid(author, body(crypto.randomUUID()));
      await invalid(author, body(await photo(author), 'video'));

      const story = await share(author);
      await invalid(author, body(story.media.id));
      // A story's photo cannot become a post, nor a post's photo a story.
      await post(author, '/posts', {
        type: 'photo',
        mediaId: story.media.id,
        visibility: 'public',
      }).expect(400);
      const posted = await photo(author);
      await post(author, '/posts', {
        type: 'photo',
        mediaId: posted,
        visibility: 'public',
      }).expect(201);
      await invalid(author, body(posted));
    });

    it('shares a photo once when two requests race', async () => {
      const author = await account();
      const mediaId = await photo(author);
      const body = { type: 'photo', mediaId, visibility: 'public' };

      const results = await Promise.all([
        post(author, '/stories', body),
        post(author, '/stories', body),
      ]);

      expect(
        results.map((result) => result.status).sort((a, b) => a - b),
      ).toEqual([201, 400]);
      expect((await rail(author)).mine).toHaveLength(1);
    });

    it('rejects a place from another district', async () => {
      const [author, stranger] = await Promise.all([
        account(),
        account(elsewhere),
      ]);
      const far = await share(stranger, { placeName: 'Uzak Kafe' });

      const response = await post(author, '/stories', {
        type: 'photo',
        mediaId: await photo(author),
        visibility: 'public',
        placeId: far.place?.id,
      }).expect(400);
      expect((response.body as { code: string }).code).toBe(
        'place_outside_district',
      );
    });
  });

  describe('visibility', () => {
    it('shows public stories to the district and to connections elsewhere', async () => {
      const author = await account();
      const [neighbour, stranger, farFriend] = await Promise.all([
        account(),
        account(elsewhere),
        account(elsewhere),
      ]);
      await connect(author, farFriend);
      const story = await share(author);

      expect(await seenInRail(neighbour, author)).toEqual([story.id]);
      expect(await seenInRail(stranger, author)).toEqual([]);
      expect(await seenInRail(farFriend, author)).toEqual([story.id]);
    });

    it('shows network stories to connections only', async () => {
      const author = await account();
      const [neighbour, friend] = await Promise.all([account(), account()]);
      await connect(author, friend);
      const story = await share(author, { visibility: 'network' });

      expect(await seenInRail(friend, author)).toEqual([story.id]);
      expect(await seenInRail(neighbour, author)).toEqual([]);
      await post(neighbour, `/stories/${story.id}/view`).expect(404);
      await post(friend, `/stories/${story.id}/view`).expect(204);

      // Ending the connection closes the story again.
      await del(friend, `/network/connections/${author.userId}`).expect(204);
      expect(await seenInRail(friend, author)).toEqual([]);
      await post(friend, `/stories/${story.id}/view`).expect(404);
    });

    it('hides stories between people who blocked each other', async () => {
      const [author, blocker, blocked] = await Promise.all([
        account(),
        account(),
        account(),
      ]);
      const story = await share(author);
      await put(blocker, `/network/blocks/${author.userId}`).expect(204);
      await put(author, `/network/blocks/${blocked.userId}`).expect(204);

      for (const viewer of [blocker, blocked]) {
        expect(await seenInRail(viewer, author)).toEqual([]);
        await post(viewer, `/stories/${story.id}/view`).expect(404);
      }
    });

    it('hides the stories of suspended accounts', async () => {
      const [author, neighbour] = await Promise.all([account(), account()]);
      const story = await share(author);
      expect(await seenInRail(neighbour, author)).toEqual([story.id]);

      await dataSource.query(
        "UPDATE users SET status = 'suspended' WHERE id = $1",
        [author.userId],
      );
      expect(await seenInRail(neighbour, author)).toEqual([]);
    });
  });

  describe('expiry', () => {
    it('stops showing a story once 24 hours have passed', async () => {
      const [author, neighbour] = await Promise.all([account(), account()]);
      const old = await share(author);
      const fresh = await share(author);

      await age(old.id, 23);
      expect(await seenInRail(neighbour, author)).toEqual([old.id, fresh.id]);

      await age(old.id, 1);
      expect(await seenInRail(neighbour, author)).toEqual([fresh.id]);
      expect((await rail(author)).mine.map((story) => story.id)).toEqual([
        fresh.id,
      ]);
      await post(neighbour, `/stories/${old.id}/view`).expect(404);
    });
  });

  describe('GET /stories/rail', () => {
    it('groups stories by person, oldest first within a person', async () => {
      const [viewer, author] = await Promise.all([account(), account()]);
      const first = await share(author);
      const second = await share(author);
      await age(first.id, 2);

      const { groups } = await rail(viewer);
      const group = groups.find((entry) => entry.author.id === author.userId);

      expect(group).toMatchObject({ connected: false, hasUnseen: true });
      expect(group?.stories.map((story) => story.id)).toEqual([
        first.id,
        second.id,
      ]);
      expect(groups.some((entry) => entry.author.id === viewer.userId)).toBe(
        false,
      );
    });

    it('puts connections before the district and unseen before seen', async () => {
      const viewer = await account(elsewhere);
      const [seenFriend, newFriend, neighbour] = await Promise.all([
        account(),
        account(),
        account(elsewhere),
      ]);
      await connect(viewer, seenFriend);
      await connect(viewer, newFriend);
      const watched = await share(seenFriend);
      await share(newFriend, { visibility: 'network' });
      await share(neighbour);
      await post(viewer, `/stories/${watched.id}/view`).expect(204);

      const mine = (await rail(viewer)).groups.filter((entry) =>
        [seenFriend, newFriend, neighbour].some(
          (who) => who.userId === entry.author.id,
        ),
      );

      expect(
        mine.map((entry) => [
          entry.author.id,
          entry.connected,
          entry.hasUnseen,
        ]),
      ).toEqual([
        [newFriend.userId, true, true],
        [seenFriend.userId, true, false],
        [neighbour.userId, false, true],
      ]);
    });
  });

  describe('POST /stories/:id/view', () => {
    it('remembers a viewer once, however often they watch', async () => {
      const [author, viewer] = await Promise.all([account(), account()]);
      const story = await share(author);

      await post(viewer, `/stories/${story.id}/view`).expect(204);
      await post(viewer, `/stories/${story.id}/view`).expect(204);
      await post(author, `/stories/${story.id}/view`).expect(204);

      const rows: { viewer_id: string }[] = await dataSource.query(
        'SELECT viewer_id FROM story_views WHERE story_id = $1',
        [story.id],
      );
      expect(rows).toEqual([{ viewer_id: viewer.userId }]);
      const [group] = (await rail(viewer)).groups.filter(
        (entry) => entry.author.id === author.userId,
      );
      expect(group).toMatchObject({ hasUnseen: false });
      expect(group.stories[0].seenByMe).toBe(true);
    });

    it('answers 404 for unknown and malformed ids', async () => {
      const viewer = await account();
      await post(viewer, `/stories/${crypto.randomUUID()}/view`).expect(404);
      await post(viewer, '/stories/not-a-uuid/view').expect(404);
    });
  });

  describe('DELETE /stories/:id', () => {
    it('lets only the author delete, and removes the file', async () => {
      const [author, neighbour] = await Promise.all([account(), account()]);
      const story = await share(author);

      await del(neighbour, `/stories/${story.id}`).expect(404);
      expect(await seenInRail(neighbour, author)).toEqual([story.id]);

      await del(author, `/stories/${story.id}`).expect(204);
      expect(await seenInRail(neighbour, author)).toEqual([]);
      expect((await rail(author)).mine).toEqual([]);
      const media: unknown[] = await dataSource.query(
        'SELECT id FROM media_assets WHERE id = $1',
        [story.media.id],
      );
      expect(media).toEqual([]);
      await del(author, `/stories/${story.id}`).expect(404);
    });
  });

  describe('GET /stories/:id', () => {
    it('returns a running story to those who may see it', async () => {
      const [author, neighbour, friend] = await Promise.all([
        account(),
        account(),
        account(),
      ]);
      await connect(author, friend);
      const story = await share(author, { visibility: 'network' });

      const mine = await get(author, `/stories/${story.id}`).expect(200);
      expect(mine.body).toMatchObject({ id: story.id, viewCount: 0 });
      const theirs = await get(friend, `/stories/${story.id}`).expect(200);
      expect(theirs.body).toMatchObject({ id: story.id, viewCount: null });
      await get(neighbour, `/stories/${story.id}`).expect(404);

      await age(story.id, 24);
      await get(friend, `/stories/${story.id}`).expect(404);
      await get(author, `/stories/${story.id}`).expect(404);
    });
  });

  describe('viewers', () => {
    const viewers = (who: Account, storyId: string, query = '') =>
      get(who, `/stories/${storyId}/viewers${query}`);

    it('tells the author who watched, most recent first', async () => {
      const [author, first, second] = await Promise.all([
        account(),
        account(),
        account(),
      ]);
      const story = await share(author);
      await post(first, `/stories/${story.id}/view`).expect(204);
      await post(second, `/stories/${story.id}/view`).expect(204);
      await post(first, `/stories/${story.id}/view`).expect(204);
      await post(author, `/stories/${story.id}/view`).expect(204);
      await dataSource.query(
        `UPDATE story_views SET viewed_at = viewed_at - interval '1 minute'
          WHERE story_id = $1 AND viewer_id = $2`,
        [story.id, first.userId],
      );

      const [mine] = (await rail(author)).mine;
      expect(mine.viewCount).toBe(2);
      const page = (await viewers(author, story.id).expect(200))
        .body as ViewersBody;
      expect(page.items.map((item) => item.user.id)).toEqual([
        second.userId,
        first.userId,
      ]);
      expect(page.items[0].user.username).toBe(second.username);
      expect(page.nextCursor).toBeNull();

      // One at a time, without gaps or repeats.
      const head = (await viewers(author, story.id, '?limit=1').expect(200))
        .body as ViewersBody;
      expect(head.items.map((item) => item.user.id)).toEqual([second.userId]);
      const rest = (
        await viewers(
          author,
          story.id,
          `?limit=1&cursor=${head.nextCursor}`,
        ).expect(200)
      ).body as ViewersBody;
      expect(rest.items.map((item) => item.user.id)).toEqual([first.userId]);
      expect(rest.nextCursor).toBeNull();
    });

    it('tells nobody else, and hides the count from them', async () => {
      const [author, viewer] = await Promise.all([account(), account()]);
      const story = await share(author);
      await post(viewer, `/stories/${story.id}/view`).expect(204);

      await viewers(viewer, story.id).expect(404);
      await viewers(author, crypto.randomUUID()).expect(404);
      await viewers(author, story.id, '?cursor=broken').expect(400);
      await viewers(author, story.id, '?limit=0').expect(400);
      await http().get(`/stories/${story.id}/viewers`).expect(401);
      const group = (await rail(viewer)).groups.find(
        (entry) => entry.author.id === author.userId,
      );
      expect(group?.stories[0].viewCount).toBeNull();
    });

    it('leaves out people on either side of a block', async () => {
      const [author, viewer, blocked] = await Promise.all([
        account(),
        account(),
        account(),
      ]);
      const story = await share(author);
      await post(viewer, `/stories/${story.id}/view`).expect(204);
      await post(blocked, `/stories/${story.id}/view`).expect(204);
      await put(author, `/network/blocks/${blocked.userId}`).expect(204);

      const page = (await viewers(author, story.id).expect(200))
        .body as ViewersBody;
      expect(page.items.map((item) => item.user.id)).toEqual([viewer.userId]);
      expect((await rail(author)).mine[0].viewCount).toBe(1);
    });
  });

  describe('POST /stories/:id/replies', () => {
    const reply = (who: Account, storyId: string, body: object) =>
      post(who, `/stories/${storyId}/replies`, body);

    async function conversations(
      who: Account,
      box: 'inbox' | 'requests' = 'inbox',
    ): Promise<ConversationBody[]> {
      const response = await get(who, `/conversations?box=${box}`).expect(200);
      return response.body as ConversationBody[];
    }

    async function messages(
      who: Account,
      conversationId: string,
    ): Promise<MessageBody[]> {
      const response = await get(
        who,
        `/conversations/${conversationId}/messages`,
      ).expect(200);
      return (response.body as { items: MessageBody[] }).items;
    }

    it('delivers words and hearts as messages to the author', async () => {
      const [author, friend] = await Promise.all([account(), account()]);
      await connect(author, friend);
      const story = await share(author, { visibility: 'network' });

      const sent = await reply(friend, story.id, {
        text: '  Çok güzel!  ',
      }).expect(201);
      expect(sent.body).toMatchObject({
        type: 'story',
        text: 'Çok güzel!',
        senderId: friend.userId,
        story: { id: story.id },
      });
      const heart = await reply(friend, story.id, {
        reaction: 'heart',
      }).expect(201);
      expect(heart.body).toMatchObject({ type: 'story', text: '❤️' });

      const [thread] = await conversations(author);
      expect(thread).toMatchObject({
        peer: { id: friend.userId },
        state: 'active',
        lastMessage: { type: 'story', text: '❤️', story: { id: story.id } },
      });
      const received = await messages(author, thread.id);
      expect(received.map((message) => message.text)).toEqual([
        '❤️',
        'Çok güzel!',
      ]);
      // The author sees their own story in the message, count included.
      expect(received[0].story).toMatchObject({ id: story.id, viewCount: 0 });
    });

    it('puts a stranger’s answer into the request box, once', async () => {
      const [author, stranger] = await Promise.all([account(), account()]);
      const story = await share(author);

      await reply(stranger, story.id, { reaction: 'heart' }).expect(201);
      const again = await reply(stranger, story.id, {
        text: 'Merhaba',
      }).expect(403);
      expect((again.body as { code: string }).code).toBe(
        'message_request_pending',
      );

      expect(await conversations(author)).toEqual([]);
      const [request] = await conversations(author, 'requests');
      expect(request).toMatchObject({
        peer: { id: stranger.userId },
        state: 'request',
        lastMessage: { type: 'story', text: '❤️' },
      });
    });

    it('refuses hidden, ended and own stories', async () => {
      const [author, neighbour, blocked] = await Promise.all([
        account(),
        account(),
        account(),
      ]);
      const hidden = await share(author, { visibility: 'network' });
      const open = await share(author);
      const ended = await share(author);
      await age(ended.id, 24);
      await put(author, `/network/blocks/${blocked.userId}`).expect(204);

      const text = { text: 'Merhaba' };
      await reply(neighbour, hidden.id, text).expect(404);
      await reply(neighbour, ended.id, text).expect(404);
      await reply(blocked, open.id, text).expect(404);
      await reply(neighbour, crypto.randomUUID(), text).expect(404);
      await reply(author, open.id, text).expect(400);
      await http().post(`/stories/${open.id}/replies`).send(text).expect(401);
      expect(await conversations(author, 'requests')).toEqual([]);
    });

    it('rejects an answer that is empty, both or unknown', async () => {
      const [author, friend] = await Promise.all([account(), account()]);
      await connect(author, friend);
      const story = await share(author);

      for (const body of [
        {},
        { text: '   ' },
        { text: 'Merhaba', reaction: 'heart' },
        { reaction: 'fire' },
        { text: 'a'.repeat(2001) },
      ]) {
        await reply(friend, story.id, body).expect(400);
      }
      expect(await conversations(author)).toEqual([]);
    });

    it('keeps the message when the story is gone, without the story', async () => {
      const [author, friend] = await Promise.all([account(), account()]);
      await connect(author, friend);
      const ended = await share(author);
      const deleted = await share(author);
      await reply(friend, ended.id, { text: 'Bir' }).expect(201);
      await reply(friend, deleted.id, { text: 'İki' }).expect(201);

      await age(ended.id, 24);
      await del(author, `/stories/${deleted.id}`).expect(204);

      const [thread] = await conversations(friend);
      const received = await messages(friend, thread.id);
      expect(
        received.map((message) => [message.type, message.text, message.story]),
      ).toEqual([
        ['story', 'İki', null],
        ['story', 'Bir', null],
      ]);
    });

    it('adds nothing to the engagement score', async () => {
      const [author, friend] = await Promise.all([account(), account()]);
      await connect(author, friend);
      const story = await share(author);
      await post(friend, `/stories/${story.id}/view`).expect(204);
      await reply(friend, story.id, { reaction: 'heart' }).expect(201);

      const me = await get(author, '/users/me').expect(200);
      expect(
        (me.body as { stats: { engagementScore: number } }).stats
          .engagementScore,
      ).toBe(0);
    });
  });

  describe('GET /users/by-username/:username/stories', () => {
    const storiesOf = (who: Account, owner: Account) =>
      get(who, `/users/by-username/${owner.username}/stories`);
    const ids = async (who: Account, owner: Account) =>
      ((await storiesOf(who, owner).expect(200)).body as StoryBody[]).map(
        (story) => story.id,
      );

    it('lists a person’s running stories, oldest first, as the viewer may see them', async () => {
      const [author, friend, stranger] = await Promise.all([
        account(),
        account(),
        account(elsewhere),
      ]);
      await connect(author, friend);
      const open = await share(author);
      const close = await share(author, { visibility: 'network' });
      const ended = await share(author);
      await age(open.id, 2);
      await age(ended.id, 24);

      expect(await ids(author, author)).toEqual([open.id, close.id]);
      expect(await ids(friend, author)).toEqual([open.id, close.id]);
      expect(await ids(stranger, author)).toEqual([open.id]);
    });

    it('answers 404 across a block and for unknown users', async () => {
      const [author, blocked] = await Promise.all([account(), account()]);
      await share(author);
      await put(author, `/network/blocks/${blocked.userId}`).expect(204);

      await storiesOf(blocked, author).expect(404);
      await storiesOf(author, blocked).expect(404);
      await get(author, '/users/by-username/nobody_here_e2e/stories').expect(
        404,
      );
      await http()
        .get(`/users/by-username/${author.username}/stories`)
        .expect(401);
    });
  });

  describe('archive', () => {
    const keep = (who: Account, storyId: string) =>
      put(who, `/stories/${storyId}/archive`);
    const drop = (who: Account, storyId: string) =>
      del(who, `/stories/${storyId}/archive`);

    async function archive(who: Account) {
      const response = await get(who, '/stories/archive').expect(200);
      return response.body as { items: StoryBody[]; limit: number };
    }

    const exists = async (storyId: string) =>
      (
        (await dataSource.query('SELECT id FROM stories WHERE id = $1', [
          storyId,
        ])) as unknown[]
      ).length === 1;

    it('keeps a story for its author after the 24 hours', async () => {
      const [author, neighbour] = await Promise.all([account(), account()]);
      const story = await share(author, { caption: 'Saklanacak' });
      expect((await archive(author)).items).toEqual([]);

      await keep(author, story.id).expect(204);
      await keep(author, story.id).expect(204);
      expect((await rail(author)).mine[0].archived).toBe(true);
      // Others are not told what someone keeps.
      const group = (await rail(neighbour)).groups.find(
        (entry) => entry.author.id === author.userId,
      );
      expect(group?.stories[0].archived).toBe(false);

      await age(story.id, 30);
      const kept = await archive(author);
      expect(kept.limit).toBe(10);
      expect(kept.items).toHaveLength(1);
      expect(kept.items[0]).toMatchObject({
        id: story.id,
        caption: 'Saklanacak',
        archived: true,
      });
      // Still gone for everyone, the author's own rail included.
      expect((await rail(author)).mine).toEqual([]);
      expect(await seenInRail(neighbour, author)).toEqual([]);
      await get(neighbour, `/stories/${story.id}`).expect(404);
      await get(author, `/stories/${story.id}/viewers`).expect(200);
    });

    it('belongs to its author alone', async () => {
      const [author, other] = await Promise.all([account(), account()]);
      const story = await share(author);
      await keep(author, story.id).expect(204);

      await keep(other, story.id).expect(404);
      await drop(other, story.id).expect(404);
      expect((await archive(other)).items).toEqual([]);
      expect((await archive(author)).items).toHaveLength(1);
      await keep(author, crypto.randomUUID()).expect(404);
      await http().get('/stories/archive').expect(401);
      await http().put(`/stories/${story.id}/archive`).expect(401);
    });

    it('holds ten stories; the eleventh pushes the oldest out', async () => {
      const author = await account();
      const shared: StoryBody[] = [];
      for (let index = 0; index < 11; index++) {
        const story = await share(author);
        shared.push(story);
        if (index < 10) {
          await keep(author, story.id).expect(204);
          // Spread out, so that "oldest" is not a tie.
          await dataSource.query(
            `UPDATE story_archive
                SET archived_at = archived_at - make_interval(mins => $2)
              WHERE story_id = $1`,
            [story.id, 20 - index],
          );
        }
      }
      // The oldest has ended, the second oldest is still running.
      await age(shared[0].id, 30);
      expect((await archive(author)).items).toHaveLength(10);

      await keep(author, shared[10].id).expect(204);

      const kept = (await archive(author)).items.map((story) => story.id);
      expect(kept).toHaveLength(10);
      expect(kept[0]).toBe(shared[10].id);
      expect(kept).not.toContain(shared[0].id);
      expect(kept).toContain(shared[1].id);
      // Out of the archive, an ended story is gone for good.
      expect(await exists(shared[0].id)).toBe(false);
    });

    it('lets go of a story: a running one stays up, an ended one is deleted', async () => {
      const author = await account();
      const running = await share(author);
      const ended = await share(author);
      await keep(author, running.id).expect(204);
      await keep(author, ended.id).expect(204);
      await age(ended.id, 30);

      await drop(author, running.id).expect(204);
      await drop(author, running.id).expect(204);
      await drop(author, ended.id).expect(204);

      expect((await archive(author)).items).toEqual([]);
      const [mine] = (await rail(author)).mine;
      expect(mine).toMatchObject({ id: running.id, archived: false });
      expect(await exists(ended.id)).toBe(false);
      const media: unknown[] = await dataSource.query(
        'SELECT id FROM media_assets WHERE id = $1',
        [ended.media.id],
      );
      expect(media).toEqual([]);
    });

    it('goes with the story when the author deletes it', async () => {
      const author = await account();
      const story = await share(author);
      await keep(author, story.id).expect(204);

      await del(author, `/stories/${story.id}`).expect(204);
      expect((await archive(author)).items).toEqual([]);
    });
  });
});
