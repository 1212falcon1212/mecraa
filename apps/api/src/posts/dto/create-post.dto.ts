import { Transform } from 'class-transformer';
import {
  IsBoolean,
  IsIn,
  IsOptional,
  IsString,
  IsUUID,
  Length,
  MaxLength,
} from 'class-validator';
import { cleanPlaceName } from '../entities/place.entity.js';
import {
  CAPTION_MAX_LENGTH,
  POST_TYPES,
  POST_VISIBILITIES,
  type PostType,
  type PostVisibility,
} from '../entities/post.entity.js';

const trim = ({ value }: { value: unknown }): unknown =>
  typeof value === 'string' ? value.trim() : value;

export class CreatePostDto {
  @IsIn(POST_TYPES)
  type: PostType;

  /** Required for text posts (at most 280 characters); otherwise a caption. */
  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(CAPTION_MAX_LENGTH)
  text?: string;

  /**
   * A photo uploaded through `POST /media/photos` or a video uploaded
   * through `POST /media/videos`, matching the post's type.
   */
  @IsOptional()
  @IsUUID()
  mediaId?: string;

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

  @IsIn(POST_VISIBILITIES)
  visibility: PostVisibility;

  @IsOptional()
  @IsBoolean()
  commentsEnabled?: boolean;
}
