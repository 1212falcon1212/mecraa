import { Type } from 'class-transformer';
import {
  IsBoolean,
  IsInt,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import type { UserSummaryDto } from '../../users/dto/user-summary.dto.js';
import type { NotificationType } from '../notification.entities.js';

export const NOTIFICATION_PAGE_DEFAULT = 30;
export const NOTIFICATION_PAGE_MAX = 50;

export class NotificationListQueryDto {
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(NOTIFICATION_PAGE_MAX)
  limit?: number;

  @IsOptional()
  @IsString()
  @MaxLength(200)
  cursor?: string;
}

/** Which kinds of push the caller wants. */
export class NotificationPreferencesDto {
  likes: boolean;
  comments: boolean;
  shares: boolean;
  /** Connection requests and their acceptance. */
  connections: boolean;
  /** Messages and message requests. */
  messages: boolean;
}

export class UpdateNotificationPreferencesDto {
  @IsOptional()
  @IsBoolean()
  likes?: boolean;

  @IsOptional()
  @IsBoolean()
  comments?: boolean;

  @IsOptional()
  @IsBoolean()
  shares?: boolean;

  @IsOptional()
  @IsBoolean()
  connections?: boolean;

  @IsOptional()
  @IsBoolean()
  messages?: boolean;
}

export class NotificationResponseDto {
  id: string;
  type: NotificationType;
  /** The people behind it, most recent first; at most two. */
  actors: UserSummaryDto[];
  /** Everyone behind it, including those in `actors`. */
  actorCount: number;
  postId: string | null;
  commentId: string | null;
  /** The open connection request, for `connection_request`. */
  requestId: string | null;
  preview: string | null;
  read: boolean;
  /** ISO 8601; when the latest actor joined. */
  createdAt: string;
}

export class NotificationPageDto {
  items: NotificationResponseDto[];
  nextCursor: string | null;
}

export class UnreadCountDto {
  count: number;
}

/** Pushed over the socket when the caller's unread count changes. */
export interface NotificationEvent {
  type: 'notification';
  unreadCount: number;
}
