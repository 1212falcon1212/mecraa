import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { GeoModule } from '../geo/geo.module.js';
import { MediaModule } from '../media/media.module.js';
import { NetworkModule } from '../network/network.module.js';
import { PostsModule } from '../posts/posts.module.js';
import { UsersModule } from '../users/users.module.js';
import { Story, StoryArchive, StoryView } from './entities/story.entity.js';
import {
  StoriesController,
  UserStoriesController,
} from './stories.controller.js';
import { StoriesService } from './stories.service.js';

@Module({
  imports: [
    TypeOrmModule.forFeature([Story, StoryView, StoryArchive]),
    UsersModule,
    GeoModule,
    MediaModule,
    NetworkModule,
    PostsModule,
  ],
  controllers: [StoriesController, UserStoriesController],
  providers: [StoriesService],
  exports: [StoriesService],
})
export class StoriesModule {}
