import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { EngagementModule } from '../engagement/engagement.module.js';
import { GeoModule } from '../geo/geo.module.js';
import { MediaModule } from '../media/media.module.js';
import { NetworkModule } from '../network/network.module.js';
import { SearchIndexModule } from '../search/search-index.module.js';
import { UsersModule } from '../users/users.module.js';
import { Place } from './entities/place.entity.js';
import { Post, PostMedia } from './entities/post.entity.js';
import { PostEngagementController } from './post-engagement.controller.js';
import { PlacesService } from './places.service.js';
import {
  PlacesController,
  PostsController,
  UserPostsController,
} from './posts.controller.js';
import { PostsService } from './posts.service.js';

@Module({
  imports: [
    TypeOrmModule.forFeature([Post, PostMedia, Place]),
    UsersModule,
    GeoModule,
    MediaModule,
    NetworkModule,
    EngagementModule,
    SearchIndexModule,
  ],
  controllers: [
    PostsController,
    PostEngagementController,
    UserPostsController,
    PlacesController,
  ],
  providers: [PostsService, PlacesService],
  exports: [PostsService, PlacesService],
})
export class PostsModule {}
