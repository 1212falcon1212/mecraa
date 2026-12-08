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
