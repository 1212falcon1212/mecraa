import type { DataSource } from 'typeorm';

/** Number of districts in Türkiye; the bundled data file must match it. */
export const EXPECTED_DISTRICT_COUNT = 973;

export interface DistrictFeature {
  properties: { name: string; provinceCode: number; provinceName: string };
  geometry: { type: string; coordinates: unknown };
}

export interface DistrictFeatureCollection {
  features: DistrictFeature[];
}

/**
 * Loads district boundaries. Safe to run again: districts are matched on
 * province and name, so ids stay stable and only the boundary is refreshed.
 * Returns the number of rows in the table afterwards.
 */
export async function importDistricts(
  dataSource: DataSource,
  collection: DistrictFeatureCollection,
): Promise<number> {
  return dataSource.transaction(async (manager) => {
    for (const feature of collection.features) {
      const { name, provinceCode, provinceName } = feature.properties;
      await manager.query(
        `INSERT INTO districts (province_code, province_name, name, boundary)
         VALUES ($1, $2, $3,
           ST_Multi(ST_SetSRID(ST_GeomFromGeoJSON($4), 4326))::geography)
         ON CONFLICT (province_code, name) DO UPDATE
           SET province_name = EXCLUDED.province_name,
               boundary = EXCLUDED.boundary`,
        [provinceCode, provinceName, name, JSON.stringify(feature.geometry)],
      );
    }
    const rows: { count: string }[] = await manager.query(
      'SELECT count(*) AS count FROM districts',
    );
    return Number(rows[0].count);
  });
}
