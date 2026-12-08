import { Transform, Type } from 'class-transformer';
import {
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  Max,
  MaxLength,
  Min,
} from 'class-validator';
import { cleanPlaceName } from '../../posts/entities/place.entity.js';
import {
  STORY_CAPTION_MAX_LENGTH,
  STORY_TYPES,
  STORY_VISIBILITIES,
  type StoryType,
  type StoryVisibility,
} from '../entities/story.entity.js';

export class CreateStoryDto {
  @IsIn(STORY_TYPES)
  type: StoryType;

  /**
   * A photo uploaded through `POST /media/photos` or a video uploaded
   * through `POST /media/videos`, matching the story's type.
   */
  @IsUUID()
  mediaId: string;

  @IsOptional()
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  @MaxLength(STORY_CAPTION_MAX_LENGTH)
  caption?: string;

  /** An existing place in the author's district. */
  @IsOptional()
  @IsUUID()
  placeId?: string;

  /** A place by name; created in the author's district if it is new. */
  @IsOptional()
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? cleanPlaceName(value) : value,
  )
  @IsString()
  @Length(2, 80)
  placeName?: string;

  /** `public` shows the story to the district, `network` to connections. */
  @IsIn(STORY_VISIBILITIES)
  visibility: StoryVisibility;
}

export class StoryViewersQueryDto {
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
