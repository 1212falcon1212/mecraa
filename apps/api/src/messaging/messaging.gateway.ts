import type { IncomingMessage } from 'node:http';
import {
  type OnGatewayConnection,
  type OnGatewayDisconnect,
  WebSocketGateway,
} from '@nestjs/websockets';
import type { WebSocket } from 'ws';
import { SessionService } from '../auth/session.service.js';
import { MessagingHub } from './messaging.hub.js';

const BEARER_PREFIX = 'Bearer ';
/** Close code for a missing or rejected access token. */
export const WS_CLOSE_UNAUTHORIZED = 4401;

/**
 * Pushes conversation events to signed-in clients. The socket only
 * delivers; everything a client does goes through the REST API.
 */
@WebSocketGateway({ path: '/ws' })
export class MessagingGateway
  implements OnGatewayConnection, OnGatewayDisconnect
{
  private readonly owners = new WeakMap<WebSocket, string>();

  constructor(
    private readonly sessions: SessionService,
    private readonly hub: MessagingHub,
  ) {}

  async handleConnection(
    client: WebSocket,
    request: IncomingMessage,
  ): Promise<void> {
    const header = request.headers.authorization;
    try {
      if (!header?.startsWith(BEARER_PREFIX)) {
        throw new Error('Access token is missing');
      }
      const auth = await this.sessions.verifyAccessToken(
        header.slice(BEARER_PREFIX.length),
      );
      this.owners.set(client, auth.userId);
      this.hub.add(auth.userId, client);
      client.send(JSON.stringify({ type: 'ready' }));
    } catch {
      client.close(WS_CLOSE_UNAUTHORIZED, 'unauthorized');
    }
  }

  handleDisconnect(client: WebSocket): void {
    const userId = this.owners.get(client);
    if (userId) {
      this.hub.remove(userId, client);
    }
  }
}
