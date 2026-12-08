import type { DistrictResponseDto } from '../../geo/dto/district-response.dto.js';
import type { MediaResponseDto } from '../../media/dto/media-response.dto.js';
import type { UserSummaryDto } from '../../users/dto/user-summary.dto.js';
import type { PostType, PostVisibility } from '../entities/post.entity.js';

export class PlaceResponseDto {
  id: string;
  name: string;
}

/** A place as search and its own screen show it. */
export class PlaceDetailDto {
  id: string;
  name: string;
  district: DistrictResponseDto;
  /** How many public posts were shared there. */
  postCount: number;
}

export class PostResponseDto {
  id: string;
  type: PostType;
  text: string | null;
  media: MediaResponseDto[];
  place: PlaceResponseDto | null;
  district: DistrictResponseDto;
  visibility: PostVisibility;
  commentsEnabled: boolean;
  /** ISO 8601. */
  createdAt: string;
  author: UserSummaryDto;
  likeCount: number;
  commentCount: number;
  shareCount: number;
  /** Whether the caller has liked the post. */
  likedByMe: boolean;
}

export class PostPageDto {
  items: PostResponseDto[];
  /** Null when there are no more posts. */
  nextCursor: string | null;
}
