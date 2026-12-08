import type { ConfigService } from '@nestjs/config';
import type { EnvironmentVariables } from '../config/env.validation.js';
import {
  filterValue,
  SearchEngineError,
  SearchIndexService,
} from './search-index.service.js';

// Nothing listens on this port.
const settings: Record<string, string> = {
  MEILI_HOST: 'http://127.0.0.1:9',
  MEILI_MASTER_KEY: 'key',
  MEILI_INDEX_PREFIX: 'spec',
};
const config = {
  get: (name: string) => settings[name],
} as unknown as ConfigService<EnvironmentVariables, true>;

describe('SearchIndexService without Meilisearch', () => {
  const service = new SearchIndexService(config);

  it('lets the application start', async () => {
    await expect(service.onModuleInit()).resolves.toBeUndefined();
  });

  it('does not fail the write that wanted to update an index', async () => {
    service.upsert('places', [{ id: 'p1', name: 'Moda', districtId: 1 }]);
    service.remove('posts', ['p1']);

    await expect(service.flush()).resolves.toBeUndefined();
  });

  it('reports a search as failed', async () => {
    await expect(
      service.search('people', { q: 'a', filter: '', limit: 1, offset: 0 }),
    ).rejects.toBeInstanceOf(SearchEngineError);
  });
});

describe('filterValue', () => {
  it('quotes a value and escapes what would end the quote', () => {
    expect(filterValue('abc-123')).toBe('"abc-123"');
    expect(filterValue('a"b\\c')).toBe('"a\\"b\\\\c"');
  });
});
