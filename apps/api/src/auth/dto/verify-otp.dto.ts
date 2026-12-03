import { Transform } from 'class-transformer';
import {
  IsIn,
  IsOptional,
  IsString,
  Matches,
  MaxLength,
} from 'class-validator';
import { DEVICE_PLATFORMS } from '../entities/device.entity.js';
import type { DevicePlatform } from '../entities/device.entity.js';
import { normalizeTurkishMobile, TR_MOBILE_E164 } from '../phone.js';

export class VerifyOtpDto {
  @Transform(
    ({ value }: { value: unknown }) => normalizeTurkishMobile(value) ?? value,
  )
  @IsString()
  @Matches(TR_MOBILE_E164, {
    message: 'phone must be a Turkish mobile number',
  })
  phone: string;

  @IsString()
  @Matches(/^\d{6}$/, { message: 'code must be 6 digits' })
  code: string;

  @IsOptional()
  @IsIn(DEVICE_PLATFORMS)
  platform?: DevicePlatform;

  @IsOptional()
  @IsString()
  @MaxLength(100)
  deviceName?: string;
}
