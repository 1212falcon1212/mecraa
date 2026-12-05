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
