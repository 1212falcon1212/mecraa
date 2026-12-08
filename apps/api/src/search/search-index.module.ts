import { Module } from '@nestjs/common';
import { SearchIndexService } from './search-index.service.js';

/**
 * The indexes on their own, without the modules whose data they hold, so
 * that those modules can write to them.
 */
@Module({
  providers: [SearchIndexService],
  exports: [SearchIndexService],
})
export class SearchIndexModule {}
