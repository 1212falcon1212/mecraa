import type { DistrictResponseDto } from '../../geo/dto/district-response.dto.js';
import type { MediaResponseDto } from '../../media/dto/media-response.dto.js';
import type { UserSummaryDto } from '../../users/dto/user-summary.dto.js';
import type { PostType, PostVisibility } from '../entities/post.entity.js';

export class PlaceResponseDto {
  id: string;
  name: string;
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
