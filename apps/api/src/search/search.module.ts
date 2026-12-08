import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module.js';
import { NetworkModule } from '../network/network.module.js';
import { PostsModule } from '../posts/posts.module.js';
import { UsersModule } from '../users/users.module.js';
import { SearchIndexModule } from './search-index.module.js';
import { SearchController } from './search.controller.js';
import { SearchService } from './search.service.js';

@Module({
  imports: [
    SearchIndexModule,
    AuthModule,
    UsersModule,
    NetworkModule,
    PostsModule,
  ],
  controllers: [SearchController],
  providers: [SearchService],
})
export class SearchModule {}
