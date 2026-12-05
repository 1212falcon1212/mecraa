import { Logger } from '@nestjs/common';

export const PUSH_KINDS = [
  'connection_request',
  'connection_accepted',
  'like',
  'comment',
  'share',
  'message',
  'message_request',
] as const;
export type PushKind = (typeof PUSH_KINDS)[number];

/** One push, as the app needs it to word and open the notification. */
export interface PushMessage {
  /** The installations of the app it goes to. */
  tokens: string[];
  kind: PushKind;
  /** Username of whoever caused it. */
  actor: string;
  /** How many others are behind it besides the actor. */
  others: number;
  /** The start of the comment, for a comment. */
  preview: string | null;
  /** What to open: the post, or the conversation. */
  postId: string | null;
  conversationId: string | null;
}

/** Outbound push notifications. The FCM sender implements this. */
export abstract class PushSender {
  abstract send(message: PushMessage): Promise<void>;
}

/**
 * Stand-in until a push provider is configured: writes what would have
 * been sent to the API log.
 */
export class LogPushSender extends PushSender {
  private readonly logger = new Logger('Push');

  send(message: PushMessage): Promise<void> {
    this.logger.log(
      `[not sent] ${message.kind} from ${message.actor} to ${message.tokens.length} device(s)`,
    );
    return Promise.resolve();
  }
}
