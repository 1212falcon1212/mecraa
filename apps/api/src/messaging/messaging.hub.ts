import { Injectable } from '@nestjs/common';
import type {
  ConversationResponseDto,
  MessageResponseDto,
} from './dto/messaging.dto.js';

/**
 * Sent to a user whenever one of their conversations changes. `message` is
 * the new message when that is what changed, otherwise null (the thread was
 * read, accepted or deleted on another device).
 */
export interface ConversationEvent {
  type: 'conversation';
  conversation: ConversationResponseDto;
  message: MessageResponseDto | null;
}

/** A connection of the receiver came online or went offline. */
export interface PresenceEvent {
  type: 'presence';
  userId: string;
  online: boolean;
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
export class MessagingHub {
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

  emit(userId: string, event: ConversationEvent | PresenceEvent): void {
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
