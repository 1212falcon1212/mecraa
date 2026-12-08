import { NestFactory } from '@nestjs/core';
import { AppModule } from '../app.module.js';
import { PlacesService } from '../posts/places.service.js';
import { PostsService } from '../posts/posts.service.js';
import { UsersService } from '../users/users.service.js';
import { SearchIndexService } from './search-index.service.js';

// Entry point for `npm run search:reindex`: empties the indexes and fills
// them from the database. Safe to run again at any time.
const app = await NestFactory.createApplicationContext(AppModule, {
  logger: ['error', 'warn'],
});
try {
  const index = app.get(SearchIndexService);
  await index.configure();
  await index.clear('people');
  await index.clear('places');
  await index.clear('posts');
  const people = await app.get(UsersService).reindexSearch();
  const places = await app.get(PlacesService).reindexSearch();
  const posts = await app.get(PostsService).reindexSearch();
  await index.flush();
  console.log(`Indexed ${people} people, ${places} places, ${posts} posts`);
} finally {
  await app.close();
}
