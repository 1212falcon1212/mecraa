import type { DistrictResponseDto } from '../../geo/dto/district-response.dto.js';
import type { MediaResponseDto } from '../../media/dto/media-response.dto.js';
import type { PostType, PostVisibility } from '../entities/post.entity.js';

export class PlaceResponseDto {
  id: string;
  name: string;
}

export class PostAuthorDto {
  id: string;
  username: string;
  displayName: string | null;
  avatarUrl: string | null;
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
  author: PostAuthorDto;
}

export class PostPageDto {
  items: PostResponseDto[];
  /** Null when there are no more posts. */
  nextCursor: string | null;
}
