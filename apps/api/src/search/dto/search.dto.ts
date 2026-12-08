import { Transform } from 'class-transformer';
import { IsIn, IsOptional, IsString, Length, Matches } from 'class-validator';
import type {
  PlaceDetailDto,
  PostResponseDto,
} from '../../posts/dto/post-response.dto.js';
import type { UserSummaryDto } from '../../users/dto/user-summary.dto.js';

export const SEARCH_TYPES = ['all', 'people', 'places', 'posts'] as const;
export type SearchType = (typeof SEARCH_TYPES)[number];

export const SEARCH_QUERY_MAX_LENGTH = 80;

export class SearchQueryDto {
  /** What the user typed. */
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  @Length(1, SEARCH_QUERY_MAX_LENGTH)
  q: string;

  /** One kind of result, or a few of each. */
  @IsOptional()
  @IsIn(SEARCH_TYPES)
  type: SearchType = 'all';

  /** `nextCursor` of the previous page of the same group. */
  @IsOptional()
  @IsString()
  @Matches(/^\d{1,5}$/)
  cursor?: string;
}

/** One kind of result. */
export class SearchGroupDto<T> {
  items: T[];
  /** Meilisearch's estimate of everything that matches. */
  total: number;
  /** Null when there is nothing more. */
  nextCursor: string | null;
}

/** Groups that were not asked for are null. */
export class SearchResponseDto {
  people: SearchGroupDto<UserSummaryDto> | null;
  places: SearchGroupDto<PlaceDetailDto> | null;
  posts: SearchGroupDto<PostResponseDto> | null;
}
