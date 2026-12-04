import { HttpException } from '@nestjs/common';

/** Machine-readable codes the mobile app maps to localized messages. */
export type PostErrorCode =
  | 'post_input_invalid'
  | 'post_not_found'
  | 'media_invalid'
  | 'media_processing'
  | 'place_not_found'
  | 'place_outside_district'
  | 'district_required'
  | 'profile_required';

export function postError(
  status: number,
  code: PostErrorCode,
  message: string,
): HttpException {
  return new HttpException({ statusCode: status, code, message }, status);
}
