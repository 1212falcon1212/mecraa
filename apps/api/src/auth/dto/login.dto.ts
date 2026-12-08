import { Transform } from 'class-transformer';
import { IsIn, IsOptional, IsString, Length, MaxLength } from 'class-validator';
import { DEVICE_PLATFORMS } from '../entities/device.entity.js';
import type { DevicePlatform } from '../entities/device.entity.js';
import { PASSWORD_MAX_LENGTH } from '../password.js';

export class LoginDto {
  /** A phone number, a username or an e-mail address. */
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  @Length(1, 254)
  identifier: string;

  // Not held to the minimum length: a wrong password is a wrong password.
  @IsString()
  @Length(1, PASSWORD_MAX_LENGTH)
  password: string;

  @IsOptional()
  @IsIn(DEVICE_PLATFORMS)
  platform?: DevicePlatform;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  deviceName?: string;
}
