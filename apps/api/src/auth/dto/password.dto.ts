import { IsOptional, IsString, Length } from 'class-validator';
import { PASSWORD_MAX_LENGTH, PASSWORD_MIN_LENGTH } from '../password.js';
import { VerifyOtpDto } from './verify-otp.dto.js';

/** Sets the first password, or changes it when `currentPassword` is right. */
export class SetPasswordDto {
  @IsString()
  @Length(PASSWORD_MIN_LENGTH, PASSWORD_MAX_LENGTH)
  password: string;

  @IsOptional()
  @IsString()
  @Length(1, PASSWORD_MAX_LENGTH)
  currentPassword?: string;
}

/** A new password for the account of a phone number proven by SMS code. */
export class ResetPasswordDto extends VerifyOtpDto {
  @IsString()
  @Length(PASSWORD_MIN_LENGTH, PASSWORD_MAX_LENGTH)
  password: string;
}
