import { Injectable } from '@nestjs/common';

/** Anything pushed to a client; `type` tells the client what it is. */
export interface RealtimeEvent {
  type: string;
}

/** The part of a socket the hub needs. */
export interface HubSocket {
  send(data: string): void;
}

/**
 * The open sockets of every signed-in user, held in memory. This works
 * while the API runs as a single process; with more than one, events would
 * also have to travel between processes.
 */
@Injectable()
export class RealtimeHub {
  private readonly sockets = new Map<string, Set<HubSocket>>();

  /** True when this is the user's first open socket. */
  add(userId: string, socket: HubSocket): boolean {
    const open = this.sockets.get(userId);
    if (open) {
      open.add(socket);
      return false;
    }
    this.sockets.set(userId, new Set([socket]));
    return true;
  }

  /** True when this was the user's last open socket. */
  remove(userId: string, socket: HubSocket): boolean {
    const open = this.sockets.get(userId);
    if (!open?.delete(socket) || open.size > 0) {
      return false;
    }
    this.sockets.delete(userId);
    return true;
  }

  isOnline(userId: string): boolean {
    return this.sockets.has(userId);
  }

  emit<T extends RealtimeEvent>(userId: string, event: T): void {
    const data = JSON.stringify(event);
    for (const socket of this.sockets.get(userId) ?? []) {
      try {
        socket.send(data);
      } catch {
        // A socket that is closing; its close event removes it.
      }
    }
  }
}
