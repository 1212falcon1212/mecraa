import { Type } from 'class-transformer';
import {
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import type { UserSummaryDto } from '../../users/dto/user-summary.dto.js';

export class ConnectionRequestDto {
  @IsUUID()
  userId: string;
}

export const CONNECTION_PAGE_DEFAULT = 30;
export const CONNECTION_PAGE_MAX = 50;

export class ConnectionListQueryDto {
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(CONNECTION_PAGE_MAX)
  limit?: number;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  cursor?: string;
}

/** One page of somebody's connections, the newest connection first. */
export class ConnectionPageDto {
  items: UserSummaryDto[];
  /** Null on the last page. */
  nextCursor: string | null;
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
