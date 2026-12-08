import { Transform, Type } from 'class-transformer';
import {
  IsBoolean,
  IsIn,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import type { MediaResponseDto } from '../../media/dto/media-response.dto.js';
import type { PostResponseDto } from '../../posts/dto/post-response.dto.js';
import type { StoryResponseDto } from '../../stories/dto/story-response.dto.js';
import type { UserSummaryDto } from '../../users/dto/user-summary.dto.js';
import type { MemberState, MessageType } from '../messaging.entities.js';

export const MESSAGE_MAX_LENGTH = 2000;

export class OpenConversationDto {
  @IsUUID()
  userId: string;
}

export class SendMessageDto {
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(MESSAGE_MAX_LENGTH)
  text?: string;

  /** A ready photo or video the caller uploaded; instead of `text`. */
  @IsOptional()
  @IsUUID()
  mediaId?: string;

  /** With `mediaId`: the recipient can open it a single time. */
  @IsOptional()
  @IsBoolean()
  viewOnce?: boolean;
}

export const STORY_REACTIONS = ['heart'] as const;
export type StoryReaction = (typeof STORY_REACTIONS)[number];

/** An answer to a story: words, or a quick reaction. */
export class ReplyToStoryDto {
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsOptional()
  @IsString()
  @IsNotEmpty()
  @MaxLength(MESSAGE_MAX_LENGTH)
  text?: string;

  /** Instead of `text`. */
  @IsOptional()
  @IsIn(STORY_REACTIONS)
  reaction?: StoryReaction;
}

export class ConversationListQueryDto {
  /** `requests` lists threads waiting in the caller's request box. */
  @IsOptional()
  @IsIn(['inbox', 'requests'])
  box: 'inbox' | 'requests' = 'inbox';
}

export class MessagePageQueryDto {
  /** `nextCursor` of the previous page. */
  @IsOptional()
  @IsString()
  @MaxLength(200)
  cursor?: string;

  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(50)
  limit: number = 30;
}

export class MessageResponseDto {
  id: string;
  conversationId: string;
  senderId: string;
  type: MessageType;
  /** The text of a text message, or the answer of a `story` message. */
  text: string | null;
  /**
   * The photo or video. Always null for a view-once message: its file is
   * handed out once, by the open endpoint.
   */
  media: MediaResponseDto | null;
  viewOnce: boolean;
  /** View-once only: the recipient has opened it. */
  opened: boolean;
  /** The shared post; null when it is gone or the reader may not see it. */
  post: PostResponseDto | null;
  /**
   * The story a `story` message answers; null when it has ended, was
   * deleted or the reader may not see it.
   */
  story: StoryResponseDto | null;
  /** ISO 8601. */
  createdAt: string;
}

export class ConversationResponseDto {
  id: string;
  /** The other person. */
  peer: UserSummaryDto;
  /** The other person is online, as far as the caller may know. */
  peerOnline: boolean;
  /** `request` while the thread waits for the caller's acceptance. */
  state: MemberState;
  unreadCount: number;
  /** Null when the caller sees no message in the thread. */
  lastMessage: MessageResponseDto | null;
  /**
   * False when the caller may not write right now: one side blocked the
   * other, or the caller's single message to a stranger is still unanswered.
   */
  canSend: boolean;
  /**
   * True while the caller's first message to someone they are not
   * connected to waits for that person's answer.
   */
  awaitingAcceptance: boolean;
}

export class MessagePageDto {
  /** Newest first. */
  items: MessageResponseDto[];
  /** Null when there are no older messages. */
  nextCursor: string | null;
}
