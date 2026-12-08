import { Transform } from 'class-transformer';
import { IsIn, IsOptional, IsString, Matches } from 'class-validator';
import { normalizeTurkishMobile, TR_MOBILE_E164 } from '../phone.js';

/** What the code is for: opening an account, or a forgotten password. */
export const OTP_PURPOSES = ['register', 'reset'] as const;
export type OtpPurpose = (typeof OTP_PURPOSES)[number];

export class RequestOtpDto {
  @Transform(
    ({ value }: { value: unknown }) => normalizeTurkishMobile(value) ?? value,
  )
  @IsString()
  @Matches(TR_MOBILE_E164, {
    message: 'phone must be a Turkish mobile number',
  })
  phone: string;

  @IsOptional()
  @IsIn(OTP_PURPOSES)
  purpose?: OtpPurpose;
}
