import { HttpException } from '@nestjs/common';

/** Machine-readable codes the mobile app maps to localized messages. */
export type MediaErrorCode =
  'photo_missing' | 'photo_too_large' | 'photo_unsupported';

export function mediaError(
  status: number,
  code: MediaErrorCode,
  message: string,
): HttpException {
  return new HttpException({ statusCode: status, code, message }, status);
}
