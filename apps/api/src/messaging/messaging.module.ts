import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { MediaModule } from '../media/media.module.js';
import { EngagementModule } from '../engagement/engagement.module.js';
import { NetworkModule } from '../network/network.module.js';
import { PostsModule } from '../posts/posts.module.js';
import { StoriesModule } from '../stories/stories.module.js';
import { UsersModule } from '../users/users.module.js';
import {
  ConversationsController,
  PostSharesController,
  StoryRepliesController,
} from './messaging.controller.js';
import {
  Conversation,
  ConversationMember,
  Message,
} from './messaging.entities.js';
import { MessagingGateway } from './messaging.gateway.js';
import { NotificationsModule } from '../notifications/notifications.module.js';
import { RealtimeModule } from '../realtime/realtime.module.js';
import { MessagingService } from './messaging.service.js';
import { PresenceController } from './presence.controller.js';
import { PresenceService } from './presence.service.js';

@Module({
  imports: [
    TypeOrmModule.forFeature([Conversation, ConversationMember, Message]),
    UsersModule,
    NetworkModule,
    EngagementModule,
    PostsModule,
    StoriesModule,
    MediaModule,
    RealtimeModule,
    NotificationsModule,
  ],
  controllers: [
    ConversationsController,
    PostSharesController,
    StoryRepliesController,
    PresenceController,
  ],
  providers: [MessagingService, MessagingGateway, PresenceService],
  exports: [MessagingService],
})
export class MessagingModule {}
