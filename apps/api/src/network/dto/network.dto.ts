import { IsUUID } from 'class-validator';
import type { UserSummaryDto } from '../../users/dto/user-summary.dto.js';

export class ConnectionRequestDto {
  @IsUUID()
  userId: string;
}

export const CONNECTION_STATES = [
  'self',
  'none',
  'pending_sent',
  'pending_received',
  'connected',
  'blocked',
] as const;
export type ConnectionState = (typeof CONNECTION_STATES)[number];

/** How the caller and another user stand to each other. */
export class ConnectionStateDto {
  status: ConnectionState;
  /** The open request, when status is `pending_sent` or `pending_received`. */
  requestId: string | null;
}

/** A request waiting for the caller's answer. */
export class IncomingRequestDto {
  id: string;
  user: UserSummaryDto;
  /** ISO 8601. */
  createdAt: string;
}
