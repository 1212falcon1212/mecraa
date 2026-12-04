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

  add(userId: string, socket: HubSocket): void {
    const open = this.sockets.get(userId) ?? new Set<HubSocket>();
    open.add(socket);
    this.sockets.set(userId, open);
  }

  remove(userId: string, socket: HubSocket): void {
    const open = this.sockets.get(userId);
    if (!open) {
      return;
    }
    open.delete(socket);
    if (open.size === 0) {
      this.sockets.delete(userId);
    }
  }

  isOnline(userId: string): boolean {
    return this.sockets.has(userId);
  }

  emit(userId: string, event: ConversationEvent): void {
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
