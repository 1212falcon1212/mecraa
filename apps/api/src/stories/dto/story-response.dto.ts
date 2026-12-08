import type { DistrictResponseDto } from '../../geo/dto/district-response.dto.js';
import type { MediaResponseDto } from '../../media/dto/media-response.dto.js';
import type { PlaceResponseDto } from '../../posts/dto/post-response.dto.js';
import type { UserSummaryDto } from '../../users/dto/user-summary.dto.js';
import type { StoryType, StoryVisibility } from '../entities/story.entity.js';

export class StoryResponseDto {
  id: string;
  type: StoryType;
  caption: string | null;
  media: MediaResponseDto;
  place: PlaceResponseDto | null;
  district: DistrictResponseDto;
  visibility: StoryVisibility;
  /** ISO 8601. */
  createdAt: string;
  /** ISO 8601. The story is gone from this moment on. */
  expiresAt: string;
  author: UserSummaryDto;
  /** Whether the caller has watched the story. Always true for their own. */
  seenByMe: boolean;
  /** How many people watched it. Null unless the story is the caller's. */
  viewCount: number | null;
  /** The caller keeps it in their archive. Always false for others' stories. */
  archived: boolean;
}

export class StoryArchiveDto {
  /** Most recently archived first. */
  items: StoryResponseDto[];
  /** How many stories the archive holds at most. */
  limit: number;
}

export class StoryViewerDto {
  user: UserSummaryDto;
  /** ISO 8601. */
  viewedAt: string;
}

export class StoryViewerPageDto {
  /** Most recent first. */
  items: StoryViewerDto[];
  /** Null when there are no more viewers. */
  nextCursor: string | null;
}

/** One person's stories, oldest first: the order they are watched in. */
export class StoryGroupDto {
  author: UserSummaryDto;
  /** True for a connection, false for someone met through the district. */
  connected: boolean;
  hasUnseen: boolean;
  stories: StoryResponseDto[];
}

export class StoryRailDto {
  /** The caller's own stories, oldest first. */
  mine: StoryResponseDto[];
  /** Connections first, then the district; unseen before seen. */
  groups: StoryGroupDto[];
}
