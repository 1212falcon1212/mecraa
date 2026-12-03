import { Transform } from 'class-transformer';
import { IsString, Matches } from 'class-validator';
import { normalizeTurkishMobile, TR_MOBILE_E164 } from '../phone.js';

export class RequestOtpDto {
  @Transform(
    ({ value }: { value: unknown }) => normalizeTurkishMobile(value) ?? value,
  )
  @IsString()
  @Matches(TR_MOBILE_E164, {
    message: 'phone must be a Turkish mobile number',
  })
  phone: string;
}
