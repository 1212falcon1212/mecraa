import { Injectable, Logger } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { SessionService } from '../auth/session.service.js';
import { RealtimeHub } from '../realtime/realtime.hub.js';
import { UsersService } from '../users/users.service.js';
import type { NotificationPreferencesDto } from './dto/notifications.dto.js';
import {
  NotificationPreference,
  PREFERENCE_KEYS,
  type PreferenceKey,
} from './notification-preference.entity.js';
import { type PushKind, PushSender } from './push/push-sender.js';

const PREFERENCE_OF: Record<PushKind, PreferenceKey> = {
  connection_request: 'connections',
  connection_accepted: 'connections',
  like: 'likes',
  comment: 'comments',
  share: 'shares',
  message: 'messages',
  message_request: 'messages',
};

export interface PushRequest {
  recipientId: string;
  actorId: string;
  kind: PushKind;
  others?: number;
  preview?: string | null;
  postId?: string | null;
  conversationId?: string | null;
}

/**
 * Decides whether something is worth a push and hands it to the sender.
 * Nobody is pushed about a kind they turned off, and nobody is pushed
 * while the app is open in front of them: the socket already told it.
 */
@Injectable()
export class PushService {
  private readonly logger = new Logger(PushService.name);

  constructor(
    @InjectRepository(NotificationPreference)
    private readonly preferences: Repository<NotificationPreference>,
    private readonly sessions: SessionService,
    private readonly users: UsersService,
    private readonly hub: RealtimeHub,
    private readonly sender: PushSender,
  ) {}

  /** True when a push was handed to the sender. Never throws. */
  async push(request: PushRequest): Promise<boolean> {
    try {
      if (
        request.recipientId === request.actorId ||
        this.hub.isOnline(request.recipientId)
      ) {
        return false;
      }
      const wanted = await this.get(request.recipientId);
      if (!wanted[PREFERENCE_OF[request.kind]]) {
        return false;
      }
      const tokens = await this.sessions.pushTokens(request.recipientId);
      if (tokens.length === 0) {
        return false;
      }
      const actor = (await this.users.summaries([request.actorId])).get(
        request.actorId,
      );
      if (!actor) {
        return false;
      }
      await this.sender.send({
        tokens,
        kind: request.kind,
        actor: actor.username,
        others: request.others ?? 0,
        preview: request.preview ?? null,
        postId: request.postId ?? null,
        conversationId: request.conversationId ?? null,
      });
      return true;
    } catch (error) {
      this.logger.warn(`Push ${request.kind} not sent: ${String(error)}`);
      return false;
    }
  }

  /** The user's choices; everything is on until they say otherwise. */
  async get(userId: string): Promise<NotificationPreferencesDto> {
    const row = await this.preferences.findOneBy({ userId });
    return {
      likes: row?.likes ?? true,
      comments: row?.comments ?? true,
      shares: row?.shares ?? true,
      connections: row?.connections ?? true,
      messages: row?.messages ?? true,
    };
  }

  /** Changes the kinds that are named and leaves the rest. */
  async set(
    userId: string,
    changes: Partial<NotificationPreferencesDto>,
  ): Promise<NotificationPreferencesDto> {
    const next = await this.get(userId);
    for (const key of PREFERENCE_KEYS) {
      const value = changes[key];
      if (value !== undefined) {
        next[key] = value;
      }
    }
    await this.preferences.upsert(
      {
        userId,
        likes: next.likes,
        comments: next.comments,
        shares: next.shares,
        connections: next.connections,
        messages: next.messages,
      },
      ['userId'],
    );
    return next;
  }
}
