import { HttpException } from '@nestjs/common';

/** Machine-readable codes the mobile app maps to localized messages. */
export type StoryErrorCode =
  | 'story_input_invalid'
  | 'story_not_found'
  | 'media_invalid'
  | 'media_processing'
  | 'district_required'
  | 'profile_required';

export function storyError(
  status: number,
  code: StoryErrorCode,
  message: string,
): HttpException {
  return new HttpException({ statusCode: status, code, message }, status);
}
