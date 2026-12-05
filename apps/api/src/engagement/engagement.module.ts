import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { NetworkModule } from '../network/network.module.js';
import { NotificationsModule } from '../notifications/notifications.module.js';
import { UsersModule } from '../users/users.module.js';
import { EngagementService } from './engagement.service.js';
import {
  Comment,
  EngagementEvent,
  Like,
  Share,
} from './entities/engagement.entities.js';

/**
 * Has no controller of its own: likes, comments and shares are reached
 * through the post they belong to, so the posts module checks that the
 * caller may see the post and then calls this service.
 */
@Module({
  imports: [
    TypeOrmModule.forFeature([Like, Comment, Share, EngagementEvent]),
    UsersModule,
    NetworkModule,
    NotificationsModule,
  ],
  providers: [EngagementService],
  exports: [EngagementService],
})
export class EngagementModule {}
