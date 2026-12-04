import type { AddressInfo } from 'node:net';
import { INestApplication } from '@nestjs/common';
import { Test, TestingModule } from '@nestjs/testing';
import sharp from 'sharp';
import request from 'supertest';
import { App } from 'supertest/types.js';
import { DataSource } from 'typeorm';
import { WebSocket } from 'ws';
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

interface MessageBody {
  id: string;
  conversationId: string;
  senderId: string;
  type: string;
  text: string | null;
  post: { id: string } | null;
  media?: { id: string; kind: string; url: string | null } | null;
  viewOnce?: boolean;
  opened?: boolean;
  createdAt: string;
}

interface ConversationBody {
  id: string;
  peer: { id: string; username: string };
  peerOnline?: boolean;
  state: string;
  unreadCount: number;
  lastMessage: MessageBody | null;
  canSend: boolean;
}

interface MessagePage {
  items: MessageBody[];
  nextCursor: string | null;
}

interface SocketEvent {
  type: string;
  userId?: string;
  online?: boolean;
  conversation?: ConversationBody;
  message?: MessageBody | null;
}

interface Account {
  token: string;
  userId: string;
  username: string;
}

// Away from real districts and from the fixtures of the other e2e suites.
const FIXTURE_PROVINCE = 9995;

describe('Messaging (e2e)', () => {
  let app: INestApplication<App>;
  let dataSource: DataSource;
  let port: number;
  const sms = new CapturingSmsSender();
  const usedPhones: string[] = [];
  const openSockets: WebSocket[] = [];
  const storage = new InMemoryMediaStorage();
  let jpeg: Buffer;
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
    const phone = `+90502${subscriber}`;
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

  async function open(a: Account, b: Account): Promise<ConversationBody> {
    const response = await post(a, '/conversations', {
      userId: b.userId,
    }).expect(200);
    return response.body as ConversationBody;
  }

  const send = (who: Account, conversationId: string, text: string) =>
    post(who, `/conversations/${conversationId}/messages`, { text });

  async function list(
    who: Account,
    box: 'inbox' | 'requests' = 'inbox',
  ): Promise<ConversationBody[]> {
    const response = await get(who, `/conversations?box=${box}`).expect(200);
    return response.body as ConversationBody[];
  }

  async function photo(who: Account): Promise<string> {
    const response = await http()
      .post('/media/photos')
      .set('Authorization', bearer(who.token))
      .attach('file', jpeg, 'photo.jpg')
      .expect(201);
    return (response.body as { id: string }).id;
  }

  async function texts(who: Account, conversationId: string) {
    const response = await get(
      who,
      `/conversations/${conversationId}/messages`,
    ).expect(200);
    return (response.body as MessagePage).items.map((item) => item.text);
  }

  /** An open socket and everything it has received so far. */
  async function socket(who: Account | null) {
    const client = new WebSocket(`ws://127.0.0.1:${port}/ws`, {
      headers: who ? { Authorization: bearer(who.token) } : {},
    });
    openSockets.push(client);
    const events: SocketEvent[] = [];
    let wake = () => {};
    client.on('message', (data: Buffer) => {
      events.push(JSON.parse(data.toString()) as SocketEvent);
      wake();
    });
    const closed = new Promise<number>((resolve) => {
      client.on('close', (code) => resolve(code));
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
    return { client, events, closed, next };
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
    await app.listen(0, '127.0.0.1');
    port = (app.getHttpServer().address() as AddressInfo).port;
    dataSource = app.get(DataSource);
    jpeg = await sharp({
      create: { width: 40, height: 60, channels: 3, background: '#336699' },
    })
      .jpeg()
      .toBuffer();

    await importDistricts(dataSource, {
      features: [
        {
          properties: {
            name: 'Ihlamur',
            provinceCode: FIXTURE_PROVINCE,
            provinceName: 'E2E Messaging',
          },
          geometry: {
            type: 'Polygon',
            coordinates: [
              [
                [6, 0],
                [6.1, 0],
                [6.1, 0.1],
                [6, 0.1],
                [6, 0],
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
    // Conversations and messages go with the posts and the users.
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
    await http().get('/conversations').expect(401);
    await http().post('/conversations').send({}).expect(401);

    const anonymous = await socket(null);
    expect(await anonymous.closed).toBe(4401);
    const forged = await socket({ token: 'nope', userId: '', username: '' });
    expect(await forged.closed).toBe(4401);
  });

  it('lets connected users write to each other', async () => {
    const [a, b] = await Promise.all([account(), account()]);
    await connect(a, b);

    const thread = await open(a, b);
    expect(thread).toMatchObject({
      peer: { id: b.userId, username: b.username },
      state: 'active',
      unreadCount: 0,
      lastMessage: null,
      canSend: true,
    });
    // The same thread from either side, however often it is opened.
    expect((await open(b, a)).id).toBe(thread.id);
    // An empty thread is in nobody's list.
    expect(await list(a)).toEqual([]);
    expect(await list(b)).toEqual([]);

    const sent = await send(a, thread.id, '  Selam!  ').expect(201);
    expect(sent.body).toMatchObject({
      conversationId: thread.id,
      senderId: a.userId,
      type: 'text',
      text: 'Selam!',
      post: null,
    });
    await send(a, thread.id, 'Naber?').expect(201);

    expect(await list(a)).toMatchObject([
      { id: thread.id, unreadCount: 0, lastMessage: { text: 'Naber?' } },
    ]);
    expect(await list(b)).toMatchObject([
      {
        id: thread.id,
        peer: { id: a.userId },
        state: 'active',
        unreadCount: 2,
        lastMessage: { text: 'Naber?' },
        canSend: true,
      },
    ]);
    expect(await list(b, 'requests')).toEqual([]);
    // Newest first.
    expect(await texts(b, thread.id)).toEqual(['Naber?', 'Selam!']);

    await post(b, `/conversations/${thread.id}/read`).expect(204);
    expect((await list(b))[0].unreadCount).toBe(0);
    await send(b, thread.id, 'İyiyim').expect(201);
    expect((await list(a))[0]).toMatchObject({
      unreadCount: 1,
      lastMessage: { text: 'İyiyim', senderId: b.userId },
    });
  });

  it('validates input and hides threads from outsiders', async () => {
    const [a, b, outsider] = await Promise.all([
      account(),
      account(),
      account(),
    ]);
    await connect(a, b);
    const thread = await open(a, b);
    await send(a, thread.id, 'Merhaba').expect(201);

    const self = await post(a, '/conversations', { userId: a.userId });
    expect(self.status).toBe(400);
    expect(self.body).toMatchObject({ code: 'conversation_self' });
    const nobody = await post(a, '/conversations', {
      userId: '00000000-0000-4000-8000-000000000000',
    });
    expect(nobody.status).toBe(404);
    expect(nobody.body).toMatchObject({ code: 'user_not_found' });

    await send(a, thread.id, '   ').expect(400);
    await send(a, thread.id, 'x'.repeat(2001)).expect(400);
    await send(a, thread.id, 'x'.repeat(2000)).expect(201);

    for (const response of [
      await get(outsider, `/conversations/${thread.id}/messages`),
      await send(outsider, thread.id, 'Ben de buradayım'),
      await post(outsider, `/conversations/${thread.id}/read`),
      await del(outsider, `/conversations/${thread.id}`),
      await get(a, '/conversations/not-a-uuid/messages'),
    ]) {
      expect(response.status).toBe(404);
      expect(response.body).toMatchObject({ code: 'conversation_not_found' });
    }
    await get(a, `/conversations/${thread.id}/messages?cursor=bogus`).expect(
      400,
    );
  });

  it('pages through a thread', async () => {
    const [a, b] = await Promise.all([account(), account()]);
    await connect(a, b);
    const thread = await open(a, b);
    for (const text of ['1', '2', '3', '4', '5']) {
      await send(a, thread.id, text).expect(201);
    }

    const first = await get(
      b,
      `/conversations/${thread.id}/messages?limit=2`,
    ).expect(200);
    const firstPage = first.body as MessagePage;
    expect(firstPage.items.map((item) => item.text)).toEqual(['5', '4']);
    const second = await get(
      b,
      `/conversations/${thread.id}/messages?limit=2&cursor=${firstPage.nextCursor}`,
    ).expect(200);
    const secondPage = second.body as MessagePage;
    expect(secondPage.items.map((item) => item.text)).toEqual(['3', '2']);
    const third = await get(
      b,
      `/conversations/${thread.id}/messages?limit=2&cursor=${secondPage.nextCursor}`,
    ).expect(200);
    expect(third.body).toMatchObject({
      items: [{ text: '1' }],
      nextCursor: null,
    });
  });

  describe('without a connection', () => {
    it('allows a single message until the other side accepts', async () => {
      const [stranger, target] = await Promise.all([account(), account()]);
      const thread = await open(stranger, target);
      expect(thread.canSend).toBe(true);

      await send(stranger, thread.id, 'Merhaba, tanışabilir miyiz?').expect(
        201,
      );
      const second = await send(stranger, thread.id, 'Orada mısın?');
      expect(second.status).toBe(403);
      expect(second.body).toMatchObject({ code: 'message_request_pending' });
      // Two at once do not get through either.
      const burst = await Promise.all([
        send(stranger, thread.id, 'Bir'),
        send(stranger, thread.id, 'İki'),
      ]);
      expect(burst.map((response) => response.status)).toEqual([403, 403]);

      // It waits in the request box, not in the inbox.
      expect(await list(target)).toEqual([]);
      expect(await list(target, 'requests')).toMatchObject([
        {
          id: thread.id,
          peer: { id: stranger.userId },
          state: 'request',
          unreadCount: 1,
          canSend: true,
        },
      ]);
      expect(await list(stranger)).toMatchObject([
        {
          id: thread.id,
          state: 'active',
          canSend: false,
          awaitingAcceptance: true,
        },
      ]);

      await post(target, `/conversations/${thread.id}/accept`).expect(204);
      await post(target, `/conversations/${thread.id}/accept`).expect(204);
      expect(await list(target, 'requests')).toEqual([]);
      expect(await list(target)).toMatchObject([
        { id: thread.id, state: 'active' },
      ]);
      // Accepting opens the thread without connecting the two.
      expect((await list(stranger))[0].canSend).toBe(true);
      await send(stranger, thread.id, 'Teşekkürler').expect(201);
      await send(stranger, thread.id, 'Nasılsın?').expect(201);
      const state = await get(
        target,
        `/network/status/${stranger.userId}`,
      ).expect(200);
      expect(state.body).toMatchObject({ status: 'none' });
    });

    it('treats an answer as acceptance', async () => {
      const [stranger, target] = await Promise.all([account(), account()]);
      const thread = await open(stranger, target);
      await send(stranger, thread.id, 'Selam').expect(201);
      await send(stranger, thread.id, 'Bir daha').expect(403);

      await send(target, thread.id, 'Selam, buyur').expect(201);
      expect(await list(target, 'requests')).toEqual([]);
      expect(await list(target)).toMatchObject([{ id: thread.id }]);
      await send(stranger, thread.id, 'Sağ ol').expect(201);
    });

    it('keeps a deleted request closed', async () => {
      const [stranger, target] = await Promise.all([account(), account()]);
      const thread = await open(stranger, target);
      await send(stranger, thread.id, 'Selam').expect(201);

      await del(target, `/conversations/${thread.id}`).expect(204);
      expect(await list(target, 'requests')).toEqual([]);
      await send(stranger, thread.id, 'Yine ben').expect(403);
    });

    it('opens up once the two connect', async () => {
      const [a, b] = await Promise.all([account(), account()]);
      const thread = await open(a, b);
      await send(a, thread.id, 'Selam').expect(201);
      await send(a, thread.id, 'İkinci').expect(403);

      await connect(a, b);
      await send(a, thread.id, 'Artık bağlıyız').expect(201);
      expect(await list(b, 'requests')).toEqual([]);
      expect(await list(b)).toMatchObject([
        { id: thread.id, state: 'active', unreadCount: 2 },
      ]);
    });
  });

  it('keeps the thread open after the connection ends', async () => {
    const [a, b] = await Promise.all([account(), account()]);
    await connect(a, b);
    const thread = await open(a, b);
    await send(a, thread.id, 'Selam').expect(201);

    await del(a, `/network/connections/${b.userId}`).expect(204);
    await send(a, thread.id, 'Hâlâ yazabiliyorum').expect(201);
    await send(b, thread.id, 'Ben de').expect(201);
    expect(await texts(a, thread.id)).toHaveLength(3);
  });

  it('stops messages across a block but keeps the thread', async () => {
    const [a, b] = await Promise.all([account(), account()]);
    await connect(a, b);
    const thread = await open(a, b);
    await send(a, thread.id, 'Selam').expect(201);
    await send(b, thread.id, 'Selam!').expect(201);

    await put(a, `/network/blocks/${b.userId}`).expect(204);
    for (const who of [a, b]) {
      const refused = await send(who, thread.id, 'Duyuyor musun?');
      expect(refused.status).toBe(403);
      expect(refused.body).toMatchObject({ code: 'message_not_allowed' });
      // What was written stays readable on both sides.
      expect(await list(who)).toMatchObject([
        { id: thread.id, canSend: false, awaitingAcceptance: false },
      ]);
      expect(await texts(who, thread.id)).toEqual(['Selam!', 'Selam']);
    }

    // The blocked side cannot start anything new with the blocker.
    const other = await account();
    await put(other, `/network/blocks/${b.userId}`).expect(204);
    const hidden = await post(b, '/conversations', { userId: other.userId });
    expect(hidden.status).toBe(404);
    expect(hidden.body).toMatchObject({ code: 'user_not_found' });

    await del(a, `/network/blocks/${b.userId}`).expect(204);
    await send(b, thread.id, 'Geri geldim').expect(201);
  });

  it('deletes a thread for one side only', async () => {
    const [a, b] = await Promise.all([account(), account()]);
    await connect(a, b);
    const thread = await open(a, b);
    await send(a, thread.id, 'Eski mesaj').expect(201);
    await send(b, thread.id, 'Eski yanıt').expect(201);

    await del(a, `/conversations/${thread.id}`).expect(204);
    expect(await list(a)).toEqual([]);
    expect(await texts(a, thread.id)).toEqual([]);
    // Nothing changed for the other side.
    expect(await list(b)).toMatchObject([{ id: thread.id }]);
    expect(await texts(b, thread.id)).toEqual(['Eski yanıt', 'Eski mesaj']);

    // A new message brings the thread back without its past.
    await new Promise((resolve) => setTimeout(resolve, 5));
    await send(b, thread.id, 'Yeni mesaj').expect(201);
    expect(await list(a)).toMatchObject([
      { id: thread.id, unreadCount: 1, lastMessage: { text: 'Yeni mesaj' } },
    ]);
    expect(await texts(a, thread.id)).toEqual(['Yeni mesaj']);
    expect(await texts(b, thread.id)).toHaveLength(3);
  });

  it('delivers a shared post as a message', async () => {
    const [sender, friend] = await Promise.all([account(), account()]);
    await connect(sender, friend);
    const published = await post(sender, '/posts', {
      type: 'text',
      text: 'Bunu görmelisin',
      visibility: 'public',
    }).expect(201);
    const postId = (published.body as { id: string }).id;

    await post(sender, `/posts/${postId}/shares`, {
      recipientIds: [friend.userId],
    }).expect(200);

    const [thread] = await list(friend);
    expect(thread).toMatchObject({
      peer: { id: sender.userId },
      state: 'active',
      unreadCount: 1,
      lastMessage: { type: 'post', text: null, post: { id: postId } },
    });
    const page = await get(
      friend,
      `/conversations/${thread.id}/messages`,
    ).expect(200);
    expect((page.body as MessagePage).items).toMatchObject([
      { type: 'post', senderId: sender.userId, post: { id: postId } },
    ]);

    // Once the post is gone the message stays, without it.
    await dataSource.query('DELETE FROM posts WHERE id = $1', [postId]);
    const after = await get(
      friend,
      `/conversations/${thread.id}/messages`,
    ).expect(200);
    expect((after.body as MessagePage).items).toMatchObject([
      { type: 'post', post: null },
    ]);
  });

  it('pushes new messages over the socket', async () => {
    const [a, b, outsider] = await Promise.all([
      account(),
      account(),
      account(),
    ]);
    await connect(a, b);
    const thread = await open(a, b);
    const [toA, toB, toOutsider] = await Promise.all([
      socket(a),
      socket(b),
      socket(outsider),
    ]);
    await Promise.all(
      [toA, toB, toOutsider].map((each) =>
        each.next((event) => event.type === 'ready'),
      ),
    );

    const sent = await send(a, thread.id, 'Anlık mesaj').expect(201);
    const messageId = (sent.body as MessageBody).id;
    const isMessage = (event: SocketEvent) => event.message?.id === messageId;

    expect(await toB.next(isMessage)).toMatchObject({
      type: 'conversation',
      conversation: { id: thread.id, peer: { id: a.userId }, unreadCount: 1 },
      message: { text: 'Anlık mesaj', senderId: a.userId },
    });
    // The sender's other devices hear about it too.
    expect(await toA.next(isMessage)).toMatchObject({
      conversation: { id: thread.id, peer: { id: b.userId }, unreadCount: 0 },
    });

    // Reading reaches the reader's own devices only.
    await post(b, `/conversations/${thread.id}/read`).expect(204);
    expect(
      await toB.next(
        (event) =>
          event.message === null && event.conversation?.unreadCount === 0,
      ),
    ).toMatchObject({ conversation: { id: thread.id } });

    await new Promise((resolve) => setTimeout(resolve, 200));
    expect(toOutsider.events.filter((e) => e.type !== 'ready')).toEqual([]);
    expect(toA.events.filter((e) => e.message === null)).toEqual([]);

    // A closed socket is forgotten; sending still works.
    toB.client.close();
    await toB.closed;
    await send(a, thread.id, 'Kimse yok mu?').expect(201);
  });

  describe('photo and video messages', () => {
    it('sends an uploaded photo that both sides can see', async () => {
      const [a, b] = await Promise.all([account(), account()]);
      await connect(a, b);
      const thread = await open(a, b);
      const mediaId = await photo(a);

      const sent = await post(a, `/conversations/${thread.id}/messages`, {
        mediaId,
      }).expect(201);
      expect(sent.body).toMatchObject({
        type: 'photo',
        text: null,
        viewOnce: false,
        opened: false,
        media: { id: mediaId, kind: 'photo' },
      });

      const page = await get(b, `/conversations/${thread.id}/messages`);
      const [message] = (page.body as MessagePage).items;
      expect(message.media?.url).toEqual(expect.any(String));
      expect((await list(b))[0].lastMessage).toMatchObject({ type: 'photo' });
    });

    it('accepts a piece of media once, and only from its owner', async () => {
      const [a, b] = await Promise.all([account(), account()]);
      await connect(a, b);
      const thread = await open(a, b);
      const path = `/conversations/${thread.id}/messages`;
      const mediaId = await photo(a);

      await post(b, path, { mediaId }).expect(400);
      await post(a, path, { mediaId, text: 'ikisi birden' }).expect(400);
      await post(a, path, {}).expect(400);
      await post(a, path, { text: 'gizli', viewOnce: true }).expect(400);

      await post(a, path, { mediaId }).expect(201);
      const again = await post(a, path, { mediaId }).expect(400);
      expect(again.body).toMatchObject({ code: 'media_invalid' });

      // Neither can it become a post any more.
      const asPost = await post(a, '/posts', {
        type: 'photo',
        mediaId,
        visibility: 'public',
      }).expect(400);
      expect(asPost.body).toMatchObject({ code: 'media_invalid' });
    });

    it('does not take media that is already in a post', async () => {
      const [a, b] = await Promise.all([account(), account()]);
      await connect(a, b);
      const thread = await open(a, b);
      const mediaId = await photo(a);
      await post(a, '/posts', {
        type: 'photo',
        mediaId,
        visibility: 'public',
      }).expect(201);

      await post(a, `/conversations/${thread.id}/messages`, {
        mediaId,
      }).expect(400);
    });

    it('frees the media when the message is refused', async () => {
      const [a, b] = await Promise.all([account(), account()]);
      await connect(a, b);
      const thread = await open(a, b);
      const mediaId = await photo(a);
      await put(b, `/network/blocks/${a.userId}`).expect(204);

      await post(a, `/conversations/${thread.id}/messages`, {
        mediaId,
      }).expect(403);
      await post(a, '/posts', {
        type: 'photo',
        mediaId,
        visibility: 'public',
      }).expect(201);
    });
  });

  describe('view-once media', () => {
    async function viewOnce() {
      const [a, b, outsider] = await Promise.all([
        account(),
        account(),
        account(),
      ]);
      await connect(a, b);
      const thread = await open(a, b);
      const mediaId = await photo(a);
      const sent = await post(a, `/conversations/${thread.id}/messages`, {
        mediaId,
        viewOnce: true,
      }).expect(201);
      const message = sent.body as MessageBody;
      return {
        a,
        b,
        outsider,
        thread,
        message,
        openPath: `/conversations/${thread.id}/messages/${message.id}/open`,
      };
    }

    it('never lists the file, for either side', async () => {
      const { a, b, thread, message } = await viewOnce();
      expect(message).toMatchObject({
        type: 'photo',
        viewOnce: true,
        opened: false,
        media: null,
      });
      for (const who of [a, b]) {
        const page = await get(who, `/conversations/${thread.id}/messages`);
        expect((page.body as MessagePage).items).toMatchObject([
          { id: message.id, viewOnce: true, media: null },
        ]);
      }
    });

    it('serves the file to the recipient a single time', async () => {
      const { a, b, thread, message, openPath } = await viewOnce();
      const stored = storage.objects.size;
      const toA = await socket(a);
      await toA.next((event) => event.type === 'ready');

      const first = await post(b, openPath).buffer(true).expect(200);
      expect(first.headers['content-type']).toBe('image/jpeg');
      expect((await sharp(first.body as Buffer).metadata()).format).toBe(
        'jpeg',
      );
      // The file is gone from storage, not only hidden.
      expect(storage.objects.size).toBe(stored - 1);

      const second = await post(b, openPath).expect(410);
      expect(second.body).toMatchObject({ code: 'message_already_opened' });

      // The sender sees that it was opened, live and in the thread.
      expect(
        await toA.next((event) => event.message?.opened === true),
      ).toMatchObject({ message: { id: message.id, media: null } });
      const page = await get(a, `/conversations/${thread.id}/messages`);
      expect((page.body as MessagePage).items).toMatchObject([
        { id: message.id, opened: true, media: null },
      ]);
    });

    it('serves it once even when opened twice at the same moment', async () => {
      const { b, openPath } = await viewOnce();
      const results = await Promise.all([post(b, openPath), post(b, openPath)]);
      expect(
        results.map((result) => result.status).sort((x, y) => x - y),
      ).toEqual([200, 410]);
    });

    it('is closed to the sender and to outsiders', async () => {
      const { a, b, outsider, thread, openPath } = await viewOnce();
      await post(a, openPath).expect(404);
      await post(outsider, openPath).expect(404);

      // An ordinary message cannot be "opened".
      const plain = await send(a, thread.id, 'düz mesaj').expect(201);
      await post(
        b,
        `/conversations/${thread.id}/messages/${(plain.body as MessageBody).id}/open`,
      ).expect(404);
      await post(b, `/conversations/${thread.id}/messages/nope/open`).expect(
        404,
      );

      // After all that the recipient can still open it.
      await post(b, openPath).expect(200);
    });

    it('cannot be opened after the recipient deleted the thread', async () => {
      const { b, thread, openPath } = await viewOnce();
      await del(b, `/conversations/${thread.id}`).expect(204);
      await post(b, openPath).expect(404);
    });
  });

  describe('presence', () => {
    interface Presence {
      visible: boolean;
      online: { id: string }[];
    }
    const presence = async (who: Account) =>
      (await get(who, '/presence').expect(200)).body as Presence;
    const setVisible = (who: Account, visible: boolean) =>
      http()
        .put('/presence')
        .set('Authorization', bearer(who.token))
        .send({ visible });
    const isPresence =
      (who: Account, online: boolean) => (event: SocketEvent) =>
        event.type === 'presence' &&
        event.userId === who.userId &&
        event.online === online;
    const settle = () => new Promise((resolve) => setTimeout(resolve, 200));

    it('shows connections who are online, live', async () => {
      const [a, b, stranger] = await Promise.all([
        account(),
        account(),
        account(),
      ]);
      await connect(a, b);
      const thread = await open(a, b);
      await send(a, thread.id, 'Selam').expect(201);
      expect(await presence(a)).toEqual({ visible: true, online: [] });

      const [toA, toStranger] = await Promise.all([
        socket(a),
        socket(stranger),
      ]);
      await toA.next((event) => event.type === 'ready');
      await toStranger.next((event) => event.type === 'ready');

      const toB = await socket(b);
      expect(await toA.next(isPresence(b, true))).toBeDefined();
      expect((await presence(a)).online).toMatchObject([{ id: b.userId }]);
      expect((await list(a))[0].peerOnline).toBe(true);

      // A second device changes nothing; closing one of two neither.
      const second = await socket(b);
      await second.next((event) => event.type === 'ready');
      second.client.close();
      await second.closed;
      await settle();
      expect(
        toA.events.filter((event) => event.type === 'presence'),
      ).toHaveLength(1);

      toB.client.close();
      await toB.closed;
      expect(await toA.next(isPresence(b, false))).toBeDefined();
      expect((await presence(a)).online).toEqual([]);
      expect((await list(a))[0].peerOnline).toBe(false);

      // People who are not connected never hear of it.
      expect(
        toStranger.events.filter((event) => event.type === 'presence'),
      ).toEqual([]);
    });

    it('is not shown to people who are not connected', async () => {
      const [a, stranger] = await Promise.all([account(), account()]);
      const thread = await open(stranger, a);
      await send(stranger, thread.id, 'Merhaba').expect(201);
      const toA = await socket(a);
      await toA.next((event) => event.type === 'ready');

      expect((await presence(stranger)).online).toEqual([]);
      expect((await list(stranger))[0].peerOnline).toBe(false);
    });

    it('can be hidden, and whoever hides it sees nobody', async () => {
      const [a, b] = await Promise.all([account(), account()]);
      await connect(a, b);
      const [toA, toB] = await Promise.all([socket(a), socket(b)]);
      await toA.next((event) => event.type === 'ready');
      await toB.next((event) => event.type === 'ready');
      await toA.next(isPresence(b, true));

      const hidden = await setVisible(b, false).expect(200);
      expect(hidden.body).toEqual({ visible: false, online: [] });
      // The other side sees them leave, and no longer finds them online.
      expect(await toA.next(isPresence(b, false))).toBeDefined();
      expect((await presence(a)).online).toEqual([]);

      // Coming and going of others is not told to someone who hides.
      const before = toB.events.length;
      toA.client.close();
      await toA.closed;
      const again = await socket(a);
      await again.next((event) => event.type === 'ready');
      await settle();
      expect(
        toB.events.slice(before).filter((event) => event.type === 'presence'),
      ).toEqual([]);

      const shown = await setVisible(b, true).expect(200);
      expect(shown.body).toMatchObject({
        visible: true,
        online: [{ id: a.userId }],
      });
      expect(await again.next(isPresence(b, true))).toBeDefined();
    });

    it('validates the setting and needs a session', async () => {
      const a = await account();
      await http()
        .put('/presence')
        .set('Authorization', bearer(a.token))
        .send({ visible: 'evet' })
        .expect(400);
      await http().get('/presence').expect(401);
    });
  });
});
