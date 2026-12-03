import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { GeoModule } from '../geo/geo.module.js';
import { MediaModule } from '../media/media.module.js';
import { UsersModule } from '../users/users.module.js';
import { Place } from './entities/place.entity.js';
import { Post, PostMedia } from './entities/post.entity.js';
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
  ],
  controllers: [PostsController, UserPostsController, PlacesController],
  providers: [PostsService, PlacesService],
  exports: [PostsService],
})
export class PostsModule {}
