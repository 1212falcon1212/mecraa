import { HttpException } from '@nestjs/common';

/** Machine-readable codes the mobile app maps to localized messages. */
export type EngagementErrorCode =
  | 'comment_input_invalid'
  | 'comment_not_found'
  | 'comments_disabled'
  | 'share_not_allowed'
  | 'share_recipient_invalid'
  | 'share_not_found';

export function engagementError(
  status: number,
  code: EngagementErrorCode,
  message: string,
): HttpException {
  return new HttpException({ statusCode: status, code, message }, status);
}
