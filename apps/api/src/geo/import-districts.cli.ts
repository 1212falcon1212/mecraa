import dataSource from '../database/data-source.js';
import { readDistrictData } from './district-data.js';
import { EXPECTED_DISTRICT_COUNT, importDistricts } from './district-import.js';

// Entry point for `npm run geo:import`.
const collection = readDistrictData();
if (collection.features.length !== EXPECTED_DISTRICT_COUNT) {
  throw new Error(
    `Expected ${EXPECTED_DISTRICT_COUNT} districts in the data file, found ${collection.features.length}`,
  );
}

await dataSource.initialize();
try {
  const total = await importDistricts(dataSource, collection);
  console.log(
    `Imported ${collection.features.length} districts (${total} in table)`,
  );
} finally {
  await dataSource.destroy();
}
