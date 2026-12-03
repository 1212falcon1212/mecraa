import { Transform } from 'class-transformer';
import { IsString, MaxLength } from 'class-validator';
import { normalizeUsername } from '../username.js';

export class UsernameAvailabilityQueryDto {
  @IsString()
  @MaxLength(100)
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? normalizeUsername(value) : value,
  )
  username: string;
}

export type UsernameUnavailableReason = 'invalid' | 'reserved' | 'taken';

export class UsernameAvailabilityDto {
  /** The name as it would be stored. */
  username: string;
  available: boolean;
  /** Present only when the name cannot be used. */
  reason?: UsernameUnavailableReason;
}
