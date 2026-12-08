import { spawnSync } from 'node:child_process';
import { mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import ffmpegStatic from 'ffmpeg-static';
import request from 'supertest';
import { App } from 'supertest/types.js';
import { DataSource } from 'typeorm';
import { AppModule } from './../src/app.module.js';
import { configureApp } from './../src/app.setup.js';
import { SmsSender } from './../src/auth/sms/sms-sender.js';
import { EngagementService } from './../src/engagement/engagement.service.js';
import { importDistricts } from './../src/geo/district-import.js';
import { MediaService } from './../src/media/media.service.js';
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

interface PostBody {
  id: string;
  type: string;
  visibility: string;
  media: {
    kind: string;
    status: string;
    url: string | null;
    posterUrl: string | null;
    width: number;
    height: number;
    durationMs: number | null;
  }[];
  author: { id: string; username: string };
  likeCount: number;
  commentCount: number;
  shareCount: number;
  likedByMe: boolean;
}

interface PageBody {
  items: PostBody[];
  nextCursor: string | null;
}

interface CommentBody {
  id: string;
  text: string;
  author: { id: string; username: string };
}

interface StateBody {
  status: string;
  requestId: string | null;
}

interface Account {
  token: string;
  userId: string;
  username: string;
}

// Fixture districts under a province code that does not exist, away from
// real districts and from the fixtures of the other e2e suites.
const FIXTURE_PROVINCE = 9996;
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

describe('Network, feed and engagement (e2e)', () => {
  let app: INestApplication<App>;
  let dataSource: DataSource;
  const sms = new CapturingSmsSender();
  const storage = new InMemoryMediaStorage();
  const usedPhones: string[] = [];
  let home: number;
  let elsewhere: number;

  const http = () => request(app.getHttpServer());
  const bearer = (token: string) => `Bearer ${token}`;
  const get = (who: Account, path: string) =>
    http().get(path).set('Authorization', bearer(who.token));
  const post = (who: Account, path: string, body?: object) =>
    http().post(path).set('Authorization', bearer(who.token)).send(body);
  const put = (who: Account, path: string) =>
    http().put(path).set('Authorization', bearer(who.token));
  const del = (who: Account, path: string) =>
    http().delete(path).set('Authorization', bearer(who.token));

  /** A signed-in user with a profile, living in `districtId`. */
  async function account(districtId: number = home): Promise<Account> {
    const subscriber = Math.floor(Math.random() * 1e7)
      .toString()
      .padStart(7, '0');
    const phone = `+90501${subscriber}`;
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
    const who = {
      token: body.accessToken,
      userId: body.user.id,
      username: `e2e_${Math.random().toString(36).slice(2, 12)}`,
    };
    await http()
      .patch('/users/me')
      .set('Authorization', bearer(who.token))
      .send({ username: who.username, displayName: 'E2E User' })
      .expect(200);
    await http()
      .put('/users/me/district')
      .set('Authorization', bearer(who.token))
      .send({ districtId })
      .expect(200);
    return who;
  }

  async function publish(who: Account, fields: object = {}): Promise<PostBody> {
    const response = await post(who, '/posts', {
      type: 'text',
      text: 'Merhaba',
      visibility: 'public',
      ...fields,
    }).expect(201);
    return response.body as PostBody;
  }

  async function connect(a: Account, b: Account): Promise<void> {
    await post(a, '/network/requests', { userId: b.userId }).expect(200);
    const state = await post(b, '/network/requests', {
      userId: a.userId,
    }).expect(200);
    expect((state.body as StateBody).status).toBe('connected');
  }

  async function stats(who: Account) {
    const response = await get(who, '/users/me').expect(200);
    return (
      response.body as {
        stats: { engagementScore: number; networkCount: number };
      }
    ).stats;
  }

  const score = async (who: Account) => (await stats(who)).engagementScore;

  async function feedIds(who: Account, feed: 'city' | 'network') {
    const response = await get(who, `/feed/${feed}?limit=50`).expect(200);
    return (response.body as PageBody).items.map((item) => item.id);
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
    configureApp(app);
    await app.init();
    dataSource = app.get(DataSource);

    await importDistricts(dataSource, {
      features: ['Çınar', 'Dut'].map((name, index) => ({
        properties: {
          name,
          provinceCode: FIXTURE_PROVINCE,
          provinceName: 'E2E Social',
        },
        geometry: square(4 + index * 0.1, 0, 0.1),
      })),
    });
    const rows: { id: number }[] = await dataSource.query(
      'SELECT id FROM districts WHERE province_code = $1 ORDER BY name',
      [FIXTURE_PROVINCE],
    );
    [home, elsewhere] = rows.map((row) => row.id);
  });

  afterAll(async () => {
    // Everything else goes with the posts and the users.
    await dataSource.query(
      `DELETE FROM posts WHERE author_id IN
         (SELECT id FROM users WHERE phone = ANY($1))`,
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

  describe('connections', () => {
    it('require a session', async () => {
      await http().get('/network/connections').expect(401);
      await http().get('/feed/city').expect(401);
    });

    it('exist only once the other side accepts', async () => {
      const [a, b] = await Promise.all([account(), account()]);

      const sent = await post(a, '/network/requests', {
        userId: b.userId,
      }).expect(200);
      const requestId = (sent.body as StateBody).requestId;
      expect(sent.body).toEqual({ status: 'pending_sent', requestId });

      // Asking again changes nothing.
      const again = await post(a, '/network/requests', {
        userId: b.userId,
      }).expect(200);
      expect(again.body).toEqual(sent.body);

      // Not connected yet, on either side.
      expect((await get(a, '/network/connections')).body).toEqual([]);
      expect((await get(b, '/network/connections')).body).toEqual([]);
      expect(await stats(a)).toMatchObject({ networkCount: 0 });
      const seen = await get(b, `/network/status/${a.userId}`).expect(200);
      expect(seen.body).toEqual({ status: 'pending_received', requestId });
      const incoming = await get(b, '/network/requests').expect(200);
      expect(incoming.body).toMatchObject([
        { id: requestId, user: { id: a.userId, username: a.username } },
      ]);

      // Only the person who was asked can accept.
      await post(a, `/network/requests/${requestId}/accept`).expect(404);
      await post(b, `/network/requests/${requestId}/accept`).expect(204);

      const mine = await get(a, '/network/connections').expect(200);
      expect(mine.body).toMatchObject([{ id: b.userId }]);
      const theirs = await get(b, '/network/connections').expect(200);
      expect(theirs.body).toMatchObject([{ id: a.userId }]);
      expect(await stats(a)).toMatchObject({ networkCount: 1 });
      expect(await stats(b)).toMatchObject({ networkCount: 1 });
      expect((await get(a, `/network/status/${b.userId}`)).body).toEqual({
        status: 'connected',
        requestId: null,
      });
      // Accepting twice does not count twice.
      await post(b, `/network/requests/${requestId}/accept`).expect(404);
      expect(await stats(a)).toMatchObject({ networkCount: 1 });
    });

    it('can be declined, withdrawn and ended', async () => {
      const [a, b, stranger] = await Promise.all([
        account(),
        account(),
        account(),
      ]);
      const ask = async () =>
        (
          (await post(a, '/network/requests', { userId: b.userId })).body as {
            requestId: string;
          }
        ).requestId;

      // A third person cannot touch the request.
      const first = await ask();
      await del(stranger, `/network/requests/${first}`).expect(404);
      // Declined by the person asked.
      await del(b, `/network/requests/${first}`).expect(204);
      expect((await get(a, `/network/status/${b.userId}`)).body).toEqual({
        status: 'none',
        requestId: null,
      });
      // Withdrawn by the person asking.
      const second = await ask();
      await del(a, `/network/requests/${second}`).expect(204);
      expect((await get(b, '/network/requests')).body).toEqual([]);

      await connect(a, b);
      await del(stranger, `/network/connections/${a.userId}`).expect(404);
      await del(b, `/network/connections/${a.userId}`).expect(204);
      expect(await stats(a)).toMatchObject({ networkCount: 0 });
      expect(await stats(b)).toMatchObject({ networkCount: 0 });
      expect((await get(a, '/network/connections')).body).toEqual([]);
    });

    it('reject yourself and people who do not exist', async () => {
      const a = await account();

      const self = await post(a, '/network/requests', { userId: a.userId });
      expect(self.status).toBe(400);
      expect((self.body as { code: string }).code).toBe('connection_self');
      const nobody = await post(a, '/network/requests', {
        userId: '00000000-0000-4000-8000-000000000000',
      });
      expect(nobody.status).toBe(404);
      await post(a, '/network/requests', { userId: 'x' }).expect(400);
      expect((await get(a, `/network/status/${a.userId}`)).body).toEqual({
        status: 'self',
        requestId: null,
      });
    });

    it('leave one connection when both ask at once', async () => {
      const [a, b] = await Promise.all([account(), account()]);

      await Promise.all([
        post(a, '/network/requests', { userId: b.userId }),
        post(b, '/network/requests', { userId: a.userId }),
      ]);

      const rows: unknown[] = await dataSource.query(
        `SELECT id FROM connections
          WHERE requester_id = ANY($1) AND addressee_id = ANY($1)`,
        [[a.userId, b.userId]],
      );
      expect(rows).toHaveLength(1);
    });
  });

  describe('connection lists', () => {
    const listOf = (who: Account, owner: Account, query = '') =>
      get(who, `/network/connections/of/${owner.userId}${query}`);
    const names = (body: unknown) =>
      (body as { items: { username: string }[] }).items.map(
        (person) => person.username,
      );

    it('require a session', async () => {
      await http()
        .get(`/network/connections/of/${crypto.randomUUID()}`)
        .expect(401);
    });

    it('show one’s own connections, the newest first, in pages', async () => {
      const [me, first, second, third] = await Promise.all([
        account(),
        account(),
        account(),
        account(),
      ]);
      await connect(me, first);
      await connect(second, me);
      await connect(me, third);
      // A request that was not accepted is not a connection.
      const pending = await account();
      await post(pending, '/network/requests', { userId: me.userId });

      const all = await listOf(me, me).expect(200);
      expect(names(all.body)).toEqual([
        third.username,
        second.username,
        first.username,
      ]);
      expect(all.body.nextCursor).toBeNull();
      expect(all.body.items[0]).toEqual({
        id: third.userId,
        username: third.username,
        displayName: 'E2E User',
        avatarUrl: null,
      });

      const one = await listOf(me, me, '?limit=2').expect(200);
      expect(names(one.body)).toEqual([third.username, second.username]);
      const two = await listOf(
        me,
        me,
        `?limit=2&cursor=${one.body.nextCursor as string}`,
      ).expect(200);
      expect(names(two.body)).toEqual([first.username]);
      expect(two.body.nextCursor).toBeNull();

      await listOf(me, me, '?cursor=nonsense').expect(400);
      await listOf(me, me, '?limit=0').expect(400);
    });

    it('are shown to connections and to nobody else', async () => {
      const [owner, friend, stranger] = await Promise.all([
        account(),
        account(),
        account(),
      ]);
      await connect(owner, friend);

      const seen = await listOf(friend, owner).expect(200);
      expect(names(seen.body)).toEqual([friend.username]);

      const refused = await listOf(stranger, owner).expect(403);
      expect(refused.body.code).toBe('network_hidden');

      // An open request is not enough.
      await post(stranger, '/network/requests', {
        userId: owner.userId,
      }).expect(200);
      await listOf(stranger, owner).expect(403);

      const missing = await get(
        stranger,
        `/network/connections/of/${crypto.randomUUID()}`,
      ).expect(404);
      expect(missing.body.code).toBe('user_not_found');
    });

    it('close again when the connection ends', async () => {
      const [owner, friend] = await Promise.all([account(), account()]);
      await connect(owner, friend);
      await listOf(friend, owner).expect(200);

      await del(owner, `/network/connections/${friend.userId}`).expect(204);

      await listOf(friend, owner).expect(403);
      expect(names((await listOf(owner, owner).expect(200)).body)).toEqual([]);
      expect((await stats(owner)).networkCount).toBe(0);
    });

    it('leave out people on either side of a block with the viewer', async () => {
      const [owner, viewer, blockedByViewer, blockedViewer] = await Promise.all(
        [account(), account(), account(), account()],
      );
      await connect(owner, viewer);
      await connect(owner, blockedByViewer);
      await connect(owner, blockedViewer);
      await put(viewer, `/network/blocks/${blockedByViewer.userId}`).expect(
        204,
      );
      await put(blockedViewer, `/network/blocks/${viewer.userId}`).expect(204);

      expect(names((await listOf(viewer, owner).expect(200)).body)).toEqual([
        viewer.username,
      ]);
      // The owner still sees everyone.
      expect(
        names((await listOf(owner, owner).expect(200)).body).sort(),
      ).toEqual(
        [
          viewer.username,
          blockedByViewer.username,
          blockedViewer.username,
        ].sort(),
      );
    });
  });

  describe('feeds and visibility', () => {
    it('Kent Duvarı shows two people in a district each other’s public posts', async () => {
      const [a, b, far] = await Promise.all([
        account(),
        account(),
        account(elsewhere),
      ]);
      const fromA = await publish(a);
      const fromB = await publish(b);
      const hidden = await publish(a, { visibility: 'network' });
      const fromFar = await publish(far);

      for (const viewer of [a, b]) {
        const ids = await feedIds(viewer, 'city');
        expect(ids).toEqual(expect.arrayContaining([fromA.id, fromB.id]));
        // Not a post for connections, and not one from another district.
        expect(ids).not.toContain(hidden.id);
        expect(ids).not.toContain(fromFar.id);
      }
      expect(await feedIds(far, 'city')).toContain(fromFar.id);
      expect(await feedIds(far, 'city')).not.toContain(fromA.id);
    });

    it('Kent Duvarı is newest first and pages without gaps', async () => {
      const district = elsewhere;
      const author = await account(district);
      const created: string[] = [];
      for (let index = 0; index < 5; index += 1) {
        created.unshift((await publish(author, { text: `#${index}` })).id);
      }

      const seen: string[] = [];
      let cursor: string | null = null;
      do {
        const query: string = cursor ? `&cursor=${cursor}` : '';
        const response = await get(author, `/feed/city?limit=2${query}`);
        const page = response.body as PageBody;
        seen.push(...page.items.map((item) => item.id));
        cursor = page.nextCursor;
      } while (cursor !== null);

      expect(seen.filter((id) => created.includes(id))).toEqual(created);
      expect(new Set(seen).size).toBe(seen.length);
      await get(author, '/feed/city?cursor=nonsense').expect(400);
    });

    it('needs to know the district', async () => {
      const who = await account();
      await dataSource.query(
        'UPDATE users SET district_id = NULL WHERE id = $1',
        [who.userId],
      );

      const response = await get(who, '/feed/city');

      expect(response.status).toBe(409);
      expect((response.body as { code: string }).code).toBe(
        'district_required',
      );
    });

    it('network posts and the Network feed open with the connection', async () => {
      const [author, friend] = await Promise.all([
        account(),
        account(elsewhere),
      ]);
      const open = await publish(author);
      const closed = await publish(author, { visibility: 'network' });
      const posts = `/users/by-username/${author.username}/posts`;
      const listed = async () =>
        ((await get(friend, posts)).body as PageBody).items.map((p) => p.id);

      // Before: nothing in the Network feed, the network post is hidden.
      expect(await feedIds(friend, 'network')).toEqual([]);
      await get(friend, `/posts/${closed.id}`).expect(404);
      expect(await listed()).toEqual([open.id]);
      await put(friend, `/posts/${closed.id}/like`).expect(404);

      // A request alone opens nothing.
      await post(friend, '/network/requests', { userId: author.userId });
      await get(friend, `/posts/${closed.id}`).expect(404);
      expect(await feedIds(friend, 'network')).toEqual([]);

      await post(author, '/network/requests', { userId: friend.userId });

      // After: both posts, whatever district the author is in.
      expect(await feedIds(friend, 'network')).toEqual([closed.id, open.id]);
      await get(friend, `/posts/${closed.id}`).expect(200);
      expect(await listed()).toEqual([closed.id, open.id]);
      // One's own posts are not in one's Network feed.
      expect(await feedIds(author, 'network')).toEqual([]);

      await del(friend, `/network/connections/${author.userId}`).expect(204);
      await get(friend, `/posts/${closed.id}`).expect(404);
      expect(await feedIds(friend, 'network')).toEqual([]);
    });
  });

  describe('likes', () => {
    it('count once per person and can be taken back', async () => {
      const [author, fan] = await Promise.all([account(), account()]);
      const target = await publish(author);
      expect(target).toMatchObject({ likeCount: 0, likedByMe: false });

      const liked = await put(fan, `/posts/${target.id}/like`).expect(200);
      expect(liked.body).toMatchObject({ likeCount: 1, likedByMe: true });
      // Liking again is not a second like.
      const again = await put(fan, `/posts/${target.id}/like`).expect(200);
      expect(again.body).toMatchObject({ likeCount: 1, likedByMe: true });
      expect(await score(author)).toBe(1);
      // The author sees the count, but has not liked it themselves.
      const own = await get(author, `/posts/${target.id}`).expect(200);
      expect(own.body).toMatchObject({ likeCount: 1, likedByMe: false });

      const undone = await del(fan, `/posts/${target.id}/like`).expect(200);
      expect(undone.body).toMatchObject({ likeCount: 0, likedByMe: false });
      await del(fan, `/posts/${target.id}/like`).expect(200);
      expect(await score(author)).toBe(0);
    });

    it('do not count twice when sent at once', async () => {
      const [author, fan] = await Promise.all([account(), account()]);
      const target = await publish(author);

      await Promise.all(
        Array.from({ length: 6 }, () => put(fan, `/posts/${target.id}/like`)),
      );

      const seen = await get(fan, `/posts/${target.id}`).expect(200);
      expect(seen.body).toMatchObject({ likeCount: 1 });
      expect(await score(author)).toBe(1);
    });
  });

  describe('comments', () => {
    it('are listed oldest first and removed by their author or the post’s', async () => {
      const [author, a, b] = await Promise.all([
        account(),
        account(),
        account(),
      ]);
      const target = await publish(author);
      const say = async (who: Account, text: string) =>
        (await post(who, `/posts/${target.id}/comments`, { text }).expect(201))
          .body as CommentBody;

      const first = await say(a, '  İlk yorum  ');
      const second = await say(b, 'İkinci');
      const third = await say(a, 'Üçüncü');
      expect(first).toMatchObject({
        text: 'İlk yorum',
        author: { id: a.userId, username: a.username },
      });

      const page = await get(a, `/posts/${target.id}/comments?limit=2`);
      const body = page.body as { items: CommentBody[]; nextCursor: string };
      expect(body.items.map((c) => c.id)).toEqual([first.id, second.id]);
      const rest = await get(
        a,
        `/posts/${target.id}/comments?limit=2&cursor=${body.nextCursor}`,
      );
      expect(rest.body).toMatchObject({
        items: [{ id: third.id }],
        nextCursor: null,
      });
      expect((await get(a, `/posts/${target.id}`)).body).toMatchObject({
        commentCount: 3,
      });

      // Someone else's comment cannot be removed...
      await del(b, `/posts/${target.id}/comments/${first.id}`).expect(404);
      // ...except by the author of the post.
      await del(author, `/posts/${target.id}/comments/${second.id}`).expect(
        204,
      );
      await del(a, `/posts/${target.id}/comments/${first.id}`).expect(204);
      await del(a, `/posts/${target.id}/comments/${first.id}`).expect(404);
      expect((await get(a, `/posts/${target.id}`)).body).toMatchObject({
        commentCount: 1,
      });
    });

    it('are refused when empty, too long or turned off', async () => {
      const [author, fan] = await Promise.all([account(), account()]);
      const target = await publish(author);
      const silent = await publish(author, { commentsEnabled: false });

      await post(fan, `/posts/${target.id}/comments`, { text: '   ' }).expect(
        400,
      );
      await post(fan, `/posts/${target.id}/comments`, {
        text: 'x'.repeat(501),
      }).expect(400);
      const refused = await post(fan, `/posts/${silent.id}/comments`, {
        text: 'Merhaba',
      });
      expect(refused.status).toBe(403);
      expect((refused.body as { code: string }).code).toBe('comments_disabled');
      // Not even the author can comment once comments are off.
      await post(author, `/posts/${silent.id}/comments`, {
        text: 'Merhaba',
      }).expect(403);
      expect(await score(author)).toBe(0);
    });
  });

  describe('shares', () => {
    it('go only to connections and only for public posts', async () => {
      const [author, sender, friend, stranger] = await Promise.all([
        account(),
        account(),
        account(),
        account(),
      ]);
      await connect(sender, friend);
      await connect(sender, author);
      const open = await publish(author);
      const closed = await publish(author, { visibility: 'network' });

      const toStranger = await post(sender, `/posts/${open.id}/shares`, {
        recipientIds: [friend.userId, stranger.userId],
      });
      expect(toStranger.status).toBe(400);
      expect((toStranger.body as { code: string }).code).toBe(
        'share_recipient_invalid',
      );
      await post(sender, `/posts/${open.id}/shares`, {
        recipientIds: [sender.userId],
      }).expect(400);
      await post(sender, `/posts/${open.id}/shares`, {
        recipientIds: [],
      }).expect(400);
      const ofClosed = await post(sender, `/posts/${closed.id}/shares`, {
        recipientIds: [friend.userId],
      });
      expect(ofClosed.status).toBe(403);
      expect((ofClosed.body as { code: string }).code).toBe(
        'share_not_allowed',
      );
      expect(await score(author)).toBe(0);

      const shared = await post(sender, `/posts/${open.id}/shares`, {
        recipientIds: [friend.userId],
      }).expect(200);
      expect(shared.body).toMatchObject({ shareCount: 1 });
      const rows: { recipient_id: string }[] = await dataSource.query(
        'SELECT recipient_id FROM shares WHERE post_id = $1 AND sender_id = $2',
        [open.id, sender.userId],
      );
      expect(rows).toEqual([{ recipient_id: friend.userId }]);
    });
  });

  describe('engagement score', () => {
    it('rises with likes, comments and shares and falls back when they are undone', async () => {
      // The exit criterion of the phase: two people in one district.
      const [author, fan, friend, other] = await Promise.all([
        account(),
        account(),
        account(),
        account(),
      ]);
      await connect(fan, friend);
      await connect(fan, other);
      const target = await publish(author);
      const base = `/posts/${target.id}`;
      expect(await feedIds(fan, 'city')).toContain(target.id);

      await put(fan, `${base}/like`).expect(200);
      expect(await score(author)).toBe(1);

      const comment = (
        await post(fan, `${base}/comments`, { text: 'Çok güzel' }).expect(201)
      ).body as CommentBody;
      expect(await score(author)).toBe(4);
      // A second comment from the same person on the same post adds nothing.
      const extra = (
        await post(fan, `${base}/comments`, { text: 'Bir daha' }).expect(201)
      ).body as CommentBody;
      expect(await score(author)).toBe(4);

      await post(fan, `${base}/shares`, {
        recipientIds: [friend.userId],
      }).expect(200);
      expect(await score(author)).toBe(9);
      // Sending it to someone else, or to the same person again, neither.
      await post(fan, `${base}/shares`, {
        recipientIds: [friend.userId, other.userId],
      }).expect(200);
      expect(await score(author)).toBe(9);

      // Someone else's interactions count on their own.
      await put(friend, `${base}/like`).expect(200);
      expect(await score(author)).toBe(10);
      const profile = await get(fan, `/users/by-username/${author.username}`);
      expect(profile.body).toMatchObject({ stats: { engagementScore: 10 } });
      // Nobody else's score moved.
      expect(await score(fan)).toBe(0);

      // Taking things back: the points go only with the last of a kind.
      await del(fan, `${base}/comments/${extra.id}`).expect(204);
      expect(await score(author)).toBe(10);
      await del(fan, `${base}/comments/${comment.id}`).expect(204);
      expect(await score(author)).toBe(7);
      await del(fan, `${base}/shares/${other.userId}`).expect(200);
      expect(await score(author)).toBe(7);
      await del(fan, `${base}/shares/${friend.userId}`).expect(200);
      expect(await score(author)).toBe(2);
      await del(fan, `${base}/shares/${friend.userId}`).expect(404);
      await del(fan, `${base}/like`).expect(200);
      expect(await score(author)).toBe(1);
      await del(friend, `${base}/like`).expect(200);
      expect(await score(author)).toBe(0);

      // And they can be earned again.
      await put(fan, `${base}/like`).expect(200);
      expect(await score(author)).toBe(1);
    }, 15_000);

    it('ignores what people do with their own posts', async () => {
      const author = await account();
      const friend = await account();
      await connect(author, friend);
      const target = await publish(author);
      const base = `/posts/${target.id}`;

      const liked = await put(author, `${base}/like`).expect(200);
      // The like itself is real...
      expect(liked.body).toMatchObject({ likeCount: 1, likedByMe: true });
      await post(author, `${base}/comments`, { text: 'Kendi yorumum' });
      await post(author, `${base}/shares`, { recipientIds: [friend.userId] });
      // ...but it earns nothing.
      expect(await score(author)).toBe(0);

      await del(author, `${base}/like`).expect(200);
      expect(await score(author)).toBe(0);
    });

    it('is written as events and can be rebuilt from them', async () => {
      const [author, fan] = await Promise.all([account(), account()]);
      const target = await publish(author);
      const base = `/posts/${target.id}`;
      await put(fan, `${base}/like`).expect(200);
      await del(fan, `${base}/like`).expect(200);
      await put(fan, `${base}/like`).expect(200);
      await post(fan, `${base}/comments`, { text: 'Bir' }).expect(201);
      await post(fan, `${base}/comments`, { text: 'İki' }).expect(201);
      await put(author, `${base}/like`).expect(200);

      const events: { kind: string; undo: boolean; points: number }[] =
        await dataSource.query(
          `SELECT kind, undo, points FROM engagement_events
            WHERE post_id = $1 ORDER BY id`,
          [target.id],
        );
      expect(events).toEqual([
        { kind: 'like', undo: false, points: 1 },
        { kind: 'like', undo: true, points: -1 },
        { kind: 'like', undo: false, points: 1 },
        { kind: 'comment', undo: false, points: 3 },
        { kind: 'comment', undo: false, points: 0 },
        { kind: 'like', undo: false, points: 0 },
      ]);
      expect(await score(author)).toBe(4);

      // Break the cached value; the events put it right.
      await dataSource.query(
        'UPDATE users SET engagement_score = 999 WHERE id = $1',
        [author.userId],
      );
      const engagement = app.get(EngagementService);
      expect(await engagement.recomputeScore(author.userId)).toBe(4);
      expect(await score(author)).toBe(4);
    });
  });

  describe('blocks', () => {
    const block = (who: Account, other: Account) =>
      put(who, `/network/blocks/${other.userId}`);
    const state = async (who: Account, other: Account) =>
      (
        (await get(who, `/network/status/${other.userId}`).expect(200))
          .body as StateBody
      ).status;

    it('require a session', async () => {
      await http().get('/network/blocks').expect(401);
      await http().put(`/network/blocks/${crypto.randomUUID()}`).expect(401);
    });

    it('end the connection and take it out of both counters', async () => {
      const [a, b] = await Promise.all([account(), account()]);
      await connect(a, b);
      expect((await stats(a)).networkCount).toBe(1);

      await block(a, b).expect(204);
      // Blocking again changes nothing.
      await block(a, b).expect(204);

      expect((await stats(a)).networkCount).toBe(0);
      expect((await stats(b)).networkCount).toBe(0);
      expect((await get(a, '/network/connections')).body).toEqual([]);
      expect((await get(b, '/network/connections')).body).toEqual([]);
      expect(await state(a, b)).toBe('blocked');
      // The blocked side is not told.
      expect(await state(b, a)).toBe('none');
      expect((await get(a, '/network/blocks')).body).toMatchObject([
        { id: b.userId, username: b.username },
      ]);
      expect((await get(b, '/network/blocks')).body).toEqual([]);
    });

    it('drop an open request and refuse new ones', async () => {
      const [a, b] = await Promise.all([account(), account()]);
      await post(b, '/network/requests', { userId: a.userId }).expect(200);

      await block(a, b).expect(204);

      expect((await get(a, '/network/requests')).body).toEqual([]);
      const fromBlocked = await post(b, '/network/requests', {
        userId: a.userId,
      }).expect(404);
      expect((fromBlocked.body as { code: string }).code).toBe(
        'user_not_found',
      );
      const fromBlocker = await post(a, '/network/requests', {
        userId: b.userId,
      }).expect(409);
      expect((fromBlocker.body as { code: string }).code).toBe('user_blocked');
      expect((await stats(a)).networkCount).toBe(0);
    });

    it('hide the profile and the posts from the blocked user', async () => {
      const [a, b] = await Promise.all([account(), account()]);
      const mine = await publish(a);

      await block(a, b).expect(204);

      const profile = await get(b, `/users/by-username/${a.username}`);
      expect(profile.status).toBe(404);
      expect((profile.body as { code: string }).code).toBe('user_not_found');
      await get(b, `/users/by-username/${a.username}/posts`).expect(404);
      await get(b, `/posts/${mine.id}`).expect(404);
      expect(await feedIds(b, 'city')).not.toContain(mine.id);
      // Nothing can be done with a post that is not there.
      await put(b, `/posts/${mine.id}/like`).expect(404);
      await post(b, `/posts/${mine.id}/comments`, { text: 'Selam' }).expect(
        404,
      );
      await post(b, `/posts/${mine.id}/shares`, {
        recipientIds: [crypto.randomUUID()],
      }).expect(404);
    });

    it('hide the blocked user’s posts from the blocker, who still finds the profile', async () => {
      const [a, b] = await Promise.all([account(), account()]);
      const theirs = await publish(b);
      expect(await feedIds(a, 'city')).toContain(theirs.id);

      await block(a, b).expect(204);

      expect(await feedIds(a, 'city')).not.toContain(theirs.id);
      await get(a, `/posts/${theirs.id}`).expect(404);
      await put(a, `/posts/${theirs.id}/like`).expect(404);
      // The profile stays reachable so that the block can be lifted there.
      await get(a, `/users/by-username/${b.username}`).expect(200);
      const posts = await get(a, `/users/by-username/${b.username}/posts`);
      expect((posts.body as PageBody).items).toEqual([]);
    });

    it('hide each other’s comments on someone else’s post', async () => {
      const [author, a, b] = await Promise.all([
        account(),
        account(),
        account(),
      ]);
      const target = await publish(author);
      const say = (who: Account, text: string) =>
        post(who, `/posts/${target.id}/comments`, { text }).expect(201);
      await say(a, 'A buradaydı');
      await say(b, 'B buradaydı');
      const texts = async (who: Account) =>
        (
          (await get(who, `/posts/${target.id}/comments`).expect(200)).body as {
            items: CommentBody[];
          }
        ).items.map((comment) => comment.text);

      await block(a, b).expect(204);

      expect(await texts(a)).toEqual(['A buradaydı']);
      expect(await texts(b)).toEqual(['B buradaydı']);
      expect(await texts(author)).toEqual(['A buradaydı', 'B buradaydı']);
    });

    it('keep the points earlier interactions earned', async () => {
      const [author, fan] = await Promise.all([account(), account()]);
      const target = await publish(author);
      await put(fan, `/posts/${target.id}/like`).expect(200);
      expect(await score(author)).toBe(1);

      await block(author, fan).expect(204);

      expect(await score(author)).toBe(1);
    });

    it('can be lifted only by the blocker; the connection does not return', async () => {
      const [a, b] = await Promise.all([account(), account()]);
      await connect(a, b);
      const mine = await publish(a);
      await block(a, b).expect(204);

      await del(b, `/network/blocks/${a.userId}`).expect(404);
      await get(b, `/posts/${mine.id}`).expect(404);

      await del(a, `/network/blocks/${b.userId}`).expect(204);
      await del(a, `/network/blocks/${b.userId}`).expect(404);

      await get(b, `/posts/${mine.id}`).expect(200);
      await get(b, `/users/by-username/${a.username}`).expect(200);
      expect(await state(a, b)).toBe('none');
      expect((await stats(a)).networkCount).toBe(0);
      // They can ask each other again.
      await connect(a, b);
    });

    it('work in both directions at once', async () => {
      const [a, b] = await Promise.all([account(), account()]);
      await block(a, b).expect(204);
      // Being blocked does not take away the right to block back.
      await block(b, a).expect(204);

      await del(a, `/network/blocks/${b.userId}`).expect(204);
      // B's own block still stands.
      await get(a, `/users/by-username/${b.username}`).expect(404);
    });

    it('reject yourself and people who do not exist', async () => {
      const a = await account();

      const self = await block(a, a).expect(400);
      expect((self.body as { code: string }).code).toBe('block_self');
      await put(a, `/network/blocks/${crypto.randomUUID()}`).expect(404);
      await put(a, '/network/blocks/not-an-id').expect(404);
    });
  });

  describe('video posts', () => {
    let dir: string;
    let clip: Buffer;

    beforeAll(async () => {
      dir = await mkdtemp(join(tmpdir(), 'mecraa-e2e-video-'));
      const path = join(dir, 'clip.mov');
      // One second of a portrait test pattern.
      const made = spawnSync(ffmpegStatic as unknown as string, [
        '-y',
        '-f',
        'lavfi',
        '-i',
        'testsrc=duration=1:size=360x640:rate=10',
        '-pix_fmt',
        'yuv420p',
        path,
      ]);
      expect(made.status).toBe(0);
      clip = await readFile(path);
    }, 60_000);

    afterAll(() => rm(dir, { recursive: true, force: true }));

    const upload = (who: Account, file: Buffer, name: string) =>
      http()
        .post('/media/videos')
        .set('Authorization', bearer(who.token))
        .attach('file', file, name);

    it('are transcoded, then posted and shown in the feed', async () => {
      const [author, viewer] = await Promise.all([account(), account()]);

      const started = await upload(author, clip, 'clip.mov').expect(201);
      const media = started.body as { id: string; status: string };
      expect(started.body).toMatchObject({
        kind: 'video',
        status: 'processing',
        url: null,
        posterUrl: null,
      });
      // Somebody else's upload cannot be looked at.
      await get(viewer, `/media/${media.id}`).expect(404);

      await app.get(MediaService).idle();
      const ready = await get(author, `/media/${media.id}`).expect(200);
      expect(ready.body).toMatchObject({
        kind: 'video',
        status: 'ready',
        width: 360,
        height: 640,
      });
      const body = ready.body as { url: string; posterUrl: string };
      const key = (url: string) => url.replace('memory://media/', '');
      expect(storage.objects.get(key(body.url))?.contentType).toBe('video/mp4');
      expect(storage.objects.get(key(body.posterUrl))?.contentType).toBe(
        'image/jpeg',
      );

      // A video cannot be posted as a photo.
      await post(author, '/posts', {
        type: 'photo',
        mediaId: media.id,
        visibility: 'public',
      }).expect(400);
      const created = await post(author, '/posts', {
        type: 'video',
        mediaId: media.id,
        text: 'İlk video',
        visibility: 'public',
      }).expect(201);
      expect(created.body).toMatchObject({
        type: 'video',
        media: [{ kind: 'video', status: 'ready', url: body.url }],
      });
      expect(await feedIds(viewer, 'city')).toContain(
        (created.body as PostBody).id,
      );
    }, 60_000);

    it('cannot be posted before they are ready', async () => {
      const author = await account();
      const started = await upload(author, clip, 'clip.mov').expect(201);
      const media = started.body as { id: string };
      await dataSource.query(
        `UPDATE media_assets SET status = 'processing' WHERE id = $1`,
        [media.id],
      );
      await app.get(MediaService).idle();
      await dataSource.query(
        `UPDATE media_assets SET status = 'failed' WHERE id = $1`,
        [media.id],
      );

      const response = await post(author, '/posts', {
        type: 'video',
        mediaId: media.id,
        visibility: 'public',
      });

      expect(response.status).toBe(409);
      expect((response.body as { code: string }).code).toBe('media_processing');
    }, 60_000);

    it('reject files that are not videos', async () => {
      const author = await account();

      const text = await upload(author, Buffer.from('hello'), 'clip.mp4');
      expect(text.status).toBe(415);
      expect((text.body as { code: string }).code).toBe('video_unsupported');
      const none = await http()
        .post('/media/videos')
        .set('Authorization', bearer(author.token));
      expect(none.status).toBe(400);
      expect((none.body as { code: string }).code).toBe('video_missing');
      await http()
        .post('/media/videos')
        .attach('file', clip, 'c.mov')
        .expect(401);
    });
  });
});
