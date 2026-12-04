import { HttpException } from '@nestjs/common';

/** Machine-readable codes the mobile app maps to localized messages. */
export type MessagingErrorCode =
  | 'message_input_invalid'
  | 'conversation_not_found'
  | 'conversation_self'
  | 'user_not_found'
  | 'message_not_allowed'
  | 'message_request_pending'
  | 'message_not_found'
  | 'message_already_opened'
  | 'media_invalid'
  | 'media_processing';

export function messagingError(
  status: number,
  code: MessagingErrorCode,
  message: string,
): HttpException {
  return new HttpException({ statusCode: status, code, message }, status);
}
