import { HttpException } from '@nestjs/common';

/** Machine-readable codes the mobile app maps to localized messages. */
export type MediaErrorCode =
  | 'photo_missing'
  | 'photo_too_large'
  | 'photo_unsupported'
  | 'video_missing'
  | 'video_too_large'
  | 'video_too_long'
  | 'video_unsupported'
  | 'media_not_found';

export function mediaError(
  status: number,
  code: MediaErrorCode,
  message: string,
): HttpException {
  return new HttpException({ statusCode: status, code, message }, status);
}
