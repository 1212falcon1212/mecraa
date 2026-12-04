import { Transform, Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayMinSize,
  ArrayUnique,
  IsArray,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import type { UserSummaryDto } from '../../users/dto/user-summary.dto.js';
import { COMMENT_MAX_LENGTH } from '../entities/engagement.entities.js';

/** What the engagement module needs to know about a post. */
export interface PostRef {
  id: string;
  authorId: string;
}

/** A post's counters, and what the viewer has done with it. */
export class PostEngagementDto {
  likeCount: number;
  commentCount: number;
  shareCount: number;
  likedByMe: boolean;
}

export class CreateCommentDto {
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  @Length(1, COMMENT_MAX_LENGTH)
  text: string;
}

export class CommentResponseDto {
  id: string;
  text: string;
  /** ISO 8601. */
  createdAt: string;
  author: UserSummaryDto;
}

export class CommentPageDto {
  items: CommentResponseDto[];
  /** Null when there are no more comments. */
  nextCursor: string | null;
}

export class CommentPageQueryDto {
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

export class SharePostDto {
  /** Connections of the sender. */
  @IsArray()
  @ArrayMinSize(1)
  @ArrayMaxSize(20)
  @ArrayUnique()
  @IsUUID(undefined, { each: true })
  recipientIds: string[];
}
