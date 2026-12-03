import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { gunzipSync } from 'node:zlib';
import type { DistrictFeatureCollection } from './district-import.js';

/**
 * District boundaries of Türkiye, derived from OpenStreetMap through
 * geoBoundaries (ODbL). See data/README.md for how the file was produced.
 */
export const DISTRICT_DATA_PATH = join(
  import.meta.dirname,
  '../../data/districts-tr.geojson.gz',
);

export function readDistrictData(
  path: string = DISTRICT_DATA_PATH,
): DistrictFeatureCollection {
  return JSON.parse(
    gunzipSync(readFileSync(path)).toString('utf8'),
  ) as DistrictFeatureCollection;
}
