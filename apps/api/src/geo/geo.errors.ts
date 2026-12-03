import { HttpException } from '@nestjs/common';

/** Machine-readable codes the mobile app maps to localized messages. */
export type GeoErrorCode =
  'location_unsupported' | 'district_not_found' | 'district_input_invalid';

export function geoError(
  status: number,
  code: GeoErrorCode,
  message: string,
): HttpException {
  return new HttpException({ statusCode: status, code, message }, status);
}
