import { HttpException } from '@nestjs/common';

/** Machine-readable codes the mobile app maps to localized messages. */
export type ProfileErrorCode = 'username_taken' | 'username_reserved';

export function profileError(
  status: number,
  code: ProfileErrorCode,
  message: string,
): HttpException {
  return new HttpException({ statusCode: status, code, message }, status);
}
