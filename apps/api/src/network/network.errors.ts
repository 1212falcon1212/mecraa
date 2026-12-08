import { HttpException } from '@nestjs/common';

/** Machine-readable codes the mobile app maps to localized messages. */
export type NetworkErrorCode =
  | 'user_not_found'
  | 'connection_self'
  | 'request_not_found'
  | 'connection_not_found'
  | 'user_blocked'
  | 'block_self'
  | 'block_not_found'
  | 'network_hidden'
  | 'network_input_invalid';

export function networkError(
  status: number,
  code: NetworkErrorCode,
  message: string,
): HttpException {
  return new HttpException({ statusCode: status, code, message }, status);
}
