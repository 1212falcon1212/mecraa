import type { AddressInfo } from 'node:net';
import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import request from 'supertest';
import { App } from 'supertest/types.js';
import { DataSource } from 'typeorm';
import { WebSocket } from 'ws';
import { AppModule } from './../src/app.module.js';
import { configureApp } from './../src/app.setup.js';
import { SmsSender } from './../src/auth/sms/sms-sender.js';
import { importDistricts } from './../src/geo/district-import.js';
import {
  type PushMessage,
  PushSender,
} from './../src/notifications/push/push-sender.js';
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

class CapturingPushSender extends PushSender {
  readonly sent: PushMessage[] = [];

  send(message: PushMessage): Promise<void> {
    this.sent.push(message);
    return Promise.resolve();
  }
}

interface Preferences {
  likes: boolean;
  comments: boolean;
  shares: boolean;
  connections: boolean;
  messages: boolean;
}

interface NotificationBody {
  id: string;
  type: string;
  actors: { id: string; username: string }[];
  actorCount: number;
  postId: string | null;
  commentId: string | null;
  requestId: string | null;
  preview: string | null;
  read: boolean;
  createdAt: string;
}

interface NotificationPage {
  items: NotificationBody[];
  nextCursor: string | null;
}

interface SocketEvent {
  type: string;
  unreadCount?: number;
}

interface Account {
  token: string;
  userId: string;
  username: string;
}

// Away from real districts and from the fixtures of the other e2e suites.
const FIXTURE_PROVINCE = 9993;

describe('Notifications (e2e)', () => {
  let app: INestApplication<App>;
  let dataSource: DataSource;
  let port: number;
  const sms = new CapturingSmsSender();
  const pushes = new CapturingPushSender();
  const usedPhones: string[] = [];
  const openSockets: WebSocket[] = [];
  let home: number;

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

  async function account(): Promise<Account> {
    const subscriber = Math.floor(Math.random() * 1e7)
      .toString()
      .padStart(7, '0');
    const phone = `+90503${subscriber}`;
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
      .send({ districtId: home })
      .expect(200);
    return who;
  }

  async function connect(a: Account, b: Account): Promise<void> {
    await post(a, '/network/requests', { userId: b.userId }).expect(200);
    await post(b, '/network/requests', { userId: a.userId }).expect(200);
  }

  async function publish(who: Account): Promise<string> {
    const response = await post(who, '/posts', {
      type: 'text',
      text: 'Merhaba',
      visibility: 'public',
    }).expect(201);
    return (response.body as { id: string }).id;
  }

  async function page(who: Account, query = ''): Promise<NotificationPage> {
    const response = await get(who, `/notifications${query}`).expect(200);
    return response.body as NotificationPage;
  }

  const items = async (who: Account) => (await page(who)).items;

  async function unread(who: Account): Promise<number> {
    const response = await get(who, '/notifications/unread-count').expect(200);
    return (response.body as { count: number }).count;
  }

  /** Registers a phone for the account and returns its push token. */
  async function phone(who: Account): Promise<string> {
    const token = `push-${crypto.randomUUID()}`;
    await http()
      .put('/auth/push-token')
      .set('Authorization', bearer(who.token))
      .send({ token })
      .expect(204);
    return token;
  }

  /** The pushes sent to this token so far. */
  const pushed = (token: string) =>
    pushes.sent.filter((message) => message.tokens.includes(token));

  const prefer = (who: Account, changes: Partial<Preferences>) =>
    http()
      .put('/notifications/preferences')
      .set('Authorization', bearer(who.token))
      .send(changes);

  /** An open socket and everything it has received so far. */
  async function socket(who: Account) {
    const client = new WebSocket(`ws://127.0.0.1:${port}/ws`, {
      headers: { Authorization: bearer(who.token) },
    });
    openSockets.push(client);
    const events: SocketEvent[] = [];
    let wake = () => {};
    client.on('message', (data: Buffer) => {
      events.push(JSON.parse(data.toString()) as SocketEvent);
      wake();
    });
    client.on('error', () => {});
    const next = async (matches: (event: SocketEvent) => boolean) => {
      const deadline = Date.now() + 5000;
      for (;;) {
        const found = events.find(matches);
        if (found) {
          return found;
        }
        if (Date.now() > deadline) {
          throw new Error('The expected socket event did not arrive');
        }
        await new Promise<void>((resolve) => {
          wake = resolve;
          setTimeout(resolve, 100);
        });
      }
    };
    await next((event) => event.type === 'ready');
    return { events, next };
  }

  beforeAll(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    })
      .overrideProvider(SmsSender)
      .useValue(sms)
      .overrideProvider(PushSender)
      .useValue(pushes)
      .overrideProvider(MediaStorage)
      .useValue(new InMemoryMediaStorage())
      .compile();

    app = moduleFixture.createNestApplication();
    configureApp(app);
    await app.listen(0, '127.0.0.1');
    port = (app.getHttpServer().address() as AddressInfo).port;
    dataSource = app.get(DataSource);

    await importDistricts(dataSource, {
      features: [
        {
          properties: {
            name: 'Zeytinlik',
            provinceCode: FIXTURE_PROVINCE,
            provinceName: 'E2E Notifications',
          },
          geometry: {
            type: 'Polygon',
            coordinates: [
              [
                [8, 0],
                [8.1, 0],
                [8.1, 0.1],
                [8, 0.1],
                [8, 0],
              ],
            ],
          },
        },
      ],
    });
    const rows: { id: number }[] = await dataSource.query(
      'SELECT id FROM districts WHERE province_code = $1',
      [FIXTURE_PROVINCE],
    );
    home = rows[0].id;
  });

  afterAll(async () => {
    for (const client of openSockets) {
      client.terminate();
    }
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

  it('requires a session', async () => {
    await http().get('/notifications').expect(401);
    await http().get('/notifications/unread-count').expect(401);
    await http().post('/notifications/read').expect(401);
  });

  it('tells about a connection request and then about its acceptance', async () => {
    const [a, b] = await Promise.all([account(), account()]);
    const sent = await post(a, '/network/requests', {
      userId: b.userId,
    }).expect(200);
    const requestId = (sent.body as { requestId: string }).requestId;

    expect(await items(b)).toMatchObject([
      {
        type: 'connection_request',
        requestId,
        actors: [{ id: a.userId, username: a.username }],
        actorCount: 1,
        read: false,
      },
    ]);
    expect(await items(a)).toEqual([]);

    await post(b, `/network/requests/${requestId}/accept`).expect(204);

    // The answered request leaves; the one who asked hears the answer.
    expect(await items(b)).toEqual([]);
    expect(await items(a)).toMatchObject([
      { type: 'connection_accepted', actors: [{ id: b.userId }] },
    ]);
  });

  it('takes the notification back with a withdrawn or declined request', async () => {
    const [a, b] = await Promise.all([account(), account()]);
    const first = await post(a, '/network/requests', { userId: b.userId });
    const firstId = (first.body as { requestId: string }).requestId;
    expect(await unread(b)).toBe(1);

    await del(a, `/network/requests/${firstId}`).expect(204);
    expect(await items(b)).toEqual([]);
    expect(await unread(b)).toBe(0);

    const second = await post(a, '/network/requests', { userId: b.userId });
    const secondId = (second.body as { requestId: string }).requestId;
    await del(b, `/network/requests/${secondId}`).expect(204);
    expect(await items(b)).toEqual([]);
    expect(await items(a)).toEqual([]);
  });

  it('gathers the likes of a post in one line', async () => {
    const [author, one, two, three] = await Promise.all([
      account(),
      account(),
      account(),
      account(),
    ]);
    const postId = await publish(author);
    for (const fan of [one, two, three]) {
      await put(fan, `/posts/${postId}/like`).expect(200);
    }
    // Liking twice adds nobody.
    await put(three, `/posts/${postId}/like`).expect(200);

    const [line, ...rest] = await items(author);
    expect(rest).toEqual([]);
    expect(line).toMatchObject({ type: 'like', postId, actorCount: 3 });
    expect(line.actors.map((actor) => actor.id)).toEqual([
      three.userId,
      two.userId,
    ]);
    expect(await unread(author)).toBe(1);
  });

  it('takes a like back out of its line', async () => {
    const [author, one, two] = await Promise.all([
      account(),
      account(),
      account(),
    ]);
    const postId = await publish(author);
    await put(one, `/posts/${postId}/like`).expect(200);
    await put(two, `/posts/${postId}/like`).expect(200);

    await del(two, `/posts/${postId}/like`).expect(200);
    expect(await items(author)).toMatchObject([
      { type: 'like', actorCount: 1, actors: [{ id: one.userId }] },
    ]);

    await del(one, `/posts/${postId}/like`).expect(200);
    expect(await items(author)).toEqual([]);
    expect(await unread(author)).toBe(0);
  });

  it('makes a read line unread again when someone joins it', async () => {
    const [author, one, two] = await Promise.all([
      account(),
      account(),
      account(),
    ]);
    const postId = await publish(author);
    await put(one, `/posts/${postId}/like`).expect(200);
    await post(author, '/notifications/read').expect(204);
    expect(await unread(author)).toBe(0);
    expect(await items(author)).toMatchObject([{ read: true }]);

    await put(two, `/posts/${postId}/like`).expect(200);

    expect(await unread(author)).toBe(1);
    expect(await items(author)).toMatchObject([{ read: false, actorCount: 2 }]);
  });

  it('tells about each comment and forgets a deleted one', async () => {
    const [author, fan] = await Promise.all([account(), account()]);
    const postId = await publish(author);
    const long = 'ç'.repeat(300);
    const first = await post(fan, `/posts/${postId}/comments`, {
      text: 'Harika mekan seçimi!',
    }).expect(201);
    await post(fan, `/posts/${postId}/comments`, { text: long }).expect(201);

    const lines = await items(author);
    expect(lines).toMatchObject([
      { type: 'comment', postId, preview: 'ç'.repeat(140) },
      { type: 'comment', postId, preview: 'Harika mekan seçimi!' },
    ]);
    const firstId = (first.body as { id: string }).id;
    expect(lines[1].commentId).toBe(firstId);

    await del(fan, `/posts/${postId}/comments/${firstId}`).expect(204);
    expect(await items(author)).toHaveLength(1);
  });

  it('tells the author about a share once per person and takes it back', async () => {
    const [author, fan, friend, other] = await Promise.all([
      account(),
      account(),
      account(),
      account(),
    ]);
    await connect(fan, friend);
    await connect(fan, other);
    const postId = await publish(author);

    await post(fan, `/posts/${postId}/shares`, {
      recipientIds: [friend.userId, other.userId],
    }).expect(200);

    expect(await items(author)).toMatchObject([
      { type: 'share', postId, actorCount: 1, actors: [{ id: fan.userId }] },
    ]);

    await del(fan, `/posts/${postId}/shares/${friend.userId}`).expect(200);
    expect(await items(author)).toHaveLength(1);
    await del(fan, `/posts/${postId}/shares/${other.userId}`).expect(200);
    expect(await items(author)).toEqual([]);
  }, 15_000);

  it('does not tell people about what they did themselves', async () => {
    const author = await account();
    const postId = await publish(author);
    await put(author, `/posts/${postId}/like`).expect(200);
    await post(author, `/posts/${postId}/comments`, { text: 'Ben' }).expect(
      201,
    );

    expect(await items(author)).toEqual([]);
  });

  it('forgets what two users were told about each other after a block', async () => {
    const [author, fan, other] = await Promise.all([
      account(),
      account(),
      account(),
    ]);
    const postId = await publish(author);
    await put(fan, `/posts/${postId}/like`).expect(200);
    await put(other, `/posts/${postId}/like`).expect(200);
    await post(fan, `/posts/${postId}/comments`, { text: 'Selam' }).expect(201);
    const fanPost = await publish(fan);
    await put(author, `/posts/${fanPost}/like`).expect(200);

    await put(author, `/network/blocks/${fan.userId}`).expect(204);

    expect(await items(author)).toMatchObject([
      { type: 'like', actorCount: 1, actors: [{ id: other.userId }] },
    ]);
    expect(await items(fan)).toEqual([]);
  });

  it('pages from the most recently changed line', async () => {
    const [author, fan] = await Promise.all([account(), account()]);
    const postId = await publish(author);
    for (const text of ['bir', 'iki', 'üç']) {
      await post(fan, `/posts/${postId}/comments`, { text }).expect(201);
    }

    const first = await page(author, '?limit=2');
    expect(first.items.map((item) => item.preview)).toEqual(['üç', 'iki']);
    expect(first.nextCursor).not.toBeNull();
    const second = await page(
      author,
      `?limit=2&cursor=${first.nextCursor ?? ''}`,
    );
    expect(second.items.map((item) => item.preview)).toEqual(['bir']);
    expect(second.nextCursor).toBeNull();

    await get(author, '/notifications?cursor=nope').expect(400);
    await get(author, '/notifications?limit=0').expect(400);
  });

  it('pushes the unread count to the open sockets', async () => {
    const [author, fan] = await Promise.all([account(), account()]);
    const postId = await publish(author);
    const live = await socket(author);

    await put(fan, `/posts/${postId}/like`).expect(200);
    await live.next(
      (event) => event.type === 'notification' && event.unreadCount === 1,
    );

    await post(author, '/notifications/read').expect(204);
    await live.next(
      (event) => event.type === 'notification' && event.unreadCount === 0,
    );
  });

  describe('push', () => {
    it('requires a session', async () => {
      await http().put('/auth/push-token').send({ token: 'x' }).expect(401);
      await http().delete('/auth/push-token').expect(401);
      await http().get('/notifications/preferences').expect(401);
      await http().put('/notifications/preferences').send({}).expect(401);
    });

    it('reaches the phone of someone who does not have the app open', async () => {
      const [author, fan] = await Promise.all([account(), account()]);
      const token = await phone(author);
      const postId = await publish(author);

      await put(fan, `/posts/${postId}/like`).expect(200);
      await post(fan, `/posts/${postId}/comments`, { text: 'Selam' }).expect(
        201,
      );

      expect(pushed(token)).toEqual([
        {
          tokens: [token],
          kind: 'like',
          actor: fan.username,
          others: 0,
          preview: null,
          postId,
          conversationId: null,
        },
        {
          tokens: [token],
          kind: 'comment',
          actor: fan.username,
          others: 0,
          preview: 'Selam',
          postId,
          conversationId: null,
        },
      ]);
    });

    it('stays quiet while the app is open', async () => {
      const [author, fan] = await Promise.all([account(), account()]);
      const token = await phone(author);
      const postId = await publish(author);
      const live = await socket(author);

      await put(fan, `/posts/${postId}/like`).expect(200);
      await live.next((event) => event.type === 'notification');

      expect(pushed(token)).toEqual([]);
      expect(await items(author)).toHaveLength(1);
    });

    it('pushes a growing line once, then not again for a while', async () => {
      const [author, one, two] = await Promise.all([
        account(),
        account(),
        account(),
      ]);
      const token = await phone(author);
      const postId = await publish(author);

      await put(one, `/posts/${postId}/like`).expect(200);
      await put(two, `/posts/${postId}/like`).expect(200);
      expect(pushed(token)).toHaveLength(1);

      // An hour later the line may speak again, and says who else is in it.
      await dataSource.query(
        `UPDATE notifications SET pushed_at = now() - interval '2 hours'
          WHERE user_id = $1`,
        [author.userId],
      );
      const three = await account();
      await put(three, `/posts/${postId}/like`).expect(200);
      expect(pushed(token)).toHaveLength(2);
      expect(pushed(token)[1]).toMatchObject({
        kind: 'like',
        actor: three.username,
        others: 2,
      });
    });

    it('silences the kinds a user turned off, but still lists them', async () => {
      const [author, fan] = await Promise.all([account(), account()]);
      const token = await phone(author);
      const postId = await publish(author);
      const before = await get(author, '/notifications/preferences').expect(
        200,
      );
      expect(before.body).toEqual({
        likes: true,
        comments: true,
        shares: true,
        connections: true,
        messages: true,
      });

      const changed = await prefer(author, { likes: false }).expect(200);
      expect(changed.body).toMatchObject({ likes: false, comments: true });
      await prefer(author, { connections: false }).expect(200);
      const after = await get(author, '/notifications/preferences').expect(200);
      expect(after.body).toMatchObject({
        likes: false,
        connections: false,
        comments: true,
      });
      await prefer(author, { likes: 'no' } as never).expect(400);

      await put(fan, `/posts/${postId}/like`).expect(200);
      await post(fan, '/network/requests', { userId: author.userId }).expect(
        200,
      );
      await post(fan, `/posts/${postId}/comments`, { text: 'Selam' }).expect(
        201,
      );

      expect(pushed(token).map((message) => message.kind)).toEqual(['comment']);
      expect((await items(author)).map((item) => item.type).sort()).toEqual([
        'comment',
        'connection_request',
        'like',
      ]);
    });

    it('pushes messages, which the centre does not list', async () => {
      const [a, friend, stranger] = await Promise.all([
        account(),
        account(),
        account(),
      ]);
      await connect(a, friend);
      const token = await phone(a);
      pushes.sent.length = 0;

      const open = async (from: Account) => {
        const response = await post(from, '/conversations', {
          userId: a.userId,
        }).expect(200);
        return (response.body as { id: string }).id;
      };
      const withFriend = await open(friend);
      await post(friend, `/conversations/${withFriend}/messages`, {
        text: 'Selam',
      }).expect(201);
      const withStranger = await open(stranger);
      await post(stranger, `/conversations/${withStranger}/messages`, {
        text: 'Merhaba',
      }).expect(201);

      expect(pushed(token)).toMatchObject([
        { kind: 'message', actor: friend.username, conversationId: withFriend },
        {
          kind: 'message_request',
          actor: stranger.username,
          conversationId: withStranger,
        },
      ]);
      // The acceptance of the request is all the centre has.
      expect((await items(a)).map((item) => item.type)).toEqual([
        'connection_accepted',
      ]);

      await prefer(a, { messages: false }).expect(200);
      await post(friend, `/conversations/${withFriend}/messages`, {
        text: 'Orada mısın?',
      }).expect(201);
      expect(pushed(token)).toHaveLength(2);
    }, 15_000);

    it('forgets the phone on sign-out and when the token moves on', async () => {
      const [author, fan, next] = await Promise.all([
        account(),
        account(),
        account(),
      ]);
      const token = await phone(author);
      const postId = await publish(author);

      // Someone else signs in on the same phone.
      await http()
        .put('/auth/push-token')
        .set('Authorization', bearer(next.token))
        .send({ token })
        .expect(204);
      await put(fan, `/posts/${postId}/like`).expect(200);
      expect(pushed(token)).toEqual([]);

      const other = await phone(author);
      await http()
        .delete('/auth/push-token')
        .set('Authorization', bearer(author.token))
        .expect(204);
      await post(fan, `/posts/${postId}/comments`, { text: 'Selam' }).expect(
        201,
      );
      expect(pushed(other)).toEqual([]);

      const last = await phone(author);
      await post(author, '/auth/logout').expect(204);
      const rows: { push_token: string | null }[] = await dataSource.query(
        'SELECT push_token FROM devices WHERE user_id = $1',
        [author.userId],
      );
      expect(rows.map((row) => row.push_token)).not.toContain(last);

      await http().put('/auth/push-token').send({}).expect(401);
      await http()
        .put('/auth/push-token')
        .set('Authorization', bearer(fan.token))
        .send({ token: '' })
        .expect(400);
    });
  });
});
