import { HttpException } from '@nestjs/common';

/** Machine-readable codes the mobile app maps to localized messages. */
export type SearchErrorCode =
  'search_input_invalid' | 'district_required' | 'search_unavailable';

export function searchError(
  status: number,
  code: SearchErrorCode,
  message: string,
): HttpException {
  return new HttpException({ statusCode: status, code, message }, status);
}
