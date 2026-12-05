import { Injectable } from '@nestjs/common';
import { NetworkService } from '../network/network.service.js';
import type { UserSummaryDto } from '../users/dto/user-summary.dto.js';
import { UsersService } from '../users/users.service.js';
import { RealtimeHub } from '../realtime/realtime.hub.js';
import type { PresenceEvent } from './messaging.events.js';

export class PresenceResponseDto {
  /** Whether the caller shows their own presence. */
  visible: boolean;
  /** The caller's connections who are online; empty when not `visible`. */
  online: UserSummaryDto[];
}

/**
 * Who is online. Presence is derived from the open sockets and never
 * stored. It is shown between connections only, and only between people
 * who both show theirs: whoever hides their own sees nobody else's.
 */
@Injectable()
export class PresenceService {
  constructor(
    private readonly hub: RealtimeHub,
    private readonly users: UsersService,
    private readonly network: NetworkService,
  ) {}

  /** Those of `candidateIds` whose presence `viewerId` may see as online. */
  async onlineAmong(
    viewerId: string,
    candidateIds: string[],
  ): Promise<Set<string>> {
    const online = candidateIds.filter((id) => this.hub.isOnline(id));
    if (online.length === 0) {
      return new Set();
    }
    const showing = await this.users.showingPresence([viewerId, ...online]);
    if (!showing.has(viewerId)) {
      return new Set();
    }
    const connected = new Set(await this.network.connectedIds(viewerId));
    return new Set(online.filter((id) => showing.has(id) && connected.has(id)));
  }

  async overview(userId: string): Promise<PresenceResponseDto> {
    const visible = (await this.users.showingPresence([userId])).has(userId);
    const ids = visible
      ? await this.onlineAmong(userId, await this.network.connectedIds(userId))
      : new Set<string>();
    const people = await this.users.summaries([...ids]);
    return { visible, online: [...people.values()] };
  }

  /** Turns the caller's own presence on or off. */
  async setVisible(userId: string, visible: boolean): Promise<void> {
    if (!visible) {
      // Said while it may still be said.
      await this.announce(userId, false);
    }
    await this.users.setShowPresence(userId, visible);
    if (visible && this.hub.isOnline(userId)) {
      await this.announce(userId, true);
    }
  }

  /** Tells the connections who may know that `userId` came or went. */
  async announce(userId: string, online: boolean): Promise<void> {
    const connections = (await this.network.connectedIds(userId)).filter((id) =>
      this.hub.isOnline(id),
    );
    if (connections.length === 0) {
      return;
    }
    const showing = await this.users.showingPresence([userId, ...connections]);
    if (!showing.has(userId)) {
      return;
    }
    for (const id of connections) {
      if (showing.has(id)) {
        this.hub.emit(id, {
          type: 'presence',
          userId,
          online,
        } satisfies PresenceEvent);
      }
    }
  }
}
