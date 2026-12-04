import { HttpException } from '@nestjs/common';

/** Machine-readable codes the mobile app maps to localized messages. */
export type MessagingErrorCode =
  | 'message_input_invalid'
  | 'conversation_not_found'
  | 'conversation_self'
  | 'user_not_found'
  | 'message_not_allowed'
  | 'message_request_pending';

export function messagingError(
  status: number,
  code: MessagingErrorCode,
  message: string,
): HttpException {
  return new HttpException({ statusCode: status, code, message }, status);
}
