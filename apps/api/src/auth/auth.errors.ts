import { HttpException } from '@nestjs/common';

/**
 * Machine-readable error codes. The mobile app maps these to localized
 * messages, so the English `message` is for logs and API consumers only.
 */
export type AuthErrorCode =
  | 'unauthorized'
  | 'otp_invalid'
  | 'otp_expired'
  | 'otp_attempts_exceeded'
  | 'otp_resend_too_soon'
  | 'otp_rate_limited'
  | 'sms_unavailable'
  | 'session_expired'
  | 'account_suspended'
  | 'invalid_credentials'
  | 'login_locked'
  | 'phone_registered'
  | 'account_not_found'
  | 'current_password_invalid';

export function authError(
  status: number,
  code: AuthErrorCode,
  message: string,
  extra: Record<string, number> = {},
): HttpException {
  return new HttpException(
    { statusCode: status, code, message, ...extra },
    status,
  );
}
