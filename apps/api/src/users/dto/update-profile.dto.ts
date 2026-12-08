import { Transform } from 'class-transformer';
import {
  IsEmail,
  IsOptional,
  IsString,
  Length,
  Matches,
  MaxLength,
} from 'class-validator';
import { normalizeUsername, USERNAME_PATTERN } from '../username.js';

export const DISPLAY_NAME_MAX_LENGTH = 50;
export const BIO_MAX_LENGTH = 150;
export const EMAIL_MAX_LENGTH = 254;

const trimmed = ({ value }: { value: unknown }): unknown =>
  typeof value === 'string' ? value.trim() : value;

/** Only the fields that are sent change. */
export class UpdateProfileDto {
  @IsOptional()
  @IsString()
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? normalizeUsername(value) : value,
  )
  @Matches(USERNAME_PATTERN)
  username?: string;

  /** Stored in lower case. Unique. */
  @IsOptional()
  @IsString()
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim().toLowerCase() : value,
  )
  @MaxLength(EMAIL_MAX_LENGTH)
  @IsEmail()
  email?: string;

  /** Runs of whitespace collapse to one space. */
  @IsOptional()
  @IsString()
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim().replace(/\s+/g, ' ') : value,
  )
  @Length(1, DISPLAY_NAME_MAX_LENGTH)
  displayName?: string;

  /** An empty string clears the bio. */
  @IsOptional()
  @IsString()
  @Transform(trimmed)
  @MaxLength(BIO_MAX_LENGTH)
  bio?: string;
}
