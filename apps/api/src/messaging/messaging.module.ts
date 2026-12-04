import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { MediaModule } from '../media/media.module.js';
import { EngagementModule } from '../engagement/engagement.module.js';
import { NetworkModule } from '../network/network.module.js';
import { PostsModule } from '../posts/posts.module.js';
import { UsersModule } from '../users/users.module.js';
import {
  ConversationsController,
  PostSharesController,
} from './messaging.controller.js';
import {
  Conversation,
  ConversationMember,
  Message,
} from './messaging.entities.js';
import { MessagingGateway } from './messaging.gateway.js';
import { MessagingHub } from './messaging.hub.js';
import { MessagingService } from './messaging.service.js';

@Module({
  imports: [
    TypeOrmModule.forFeature([Conversation, ConversationMember, Message]),
    UsersModule,
    NetworkModule,
    EngagementModule,
    PostsModule,
    MediaModule,
  ],
  controllers: [ConversationsController, PostSharesController],
  providers: [MessagingService, MessagingHub, MessagingGateway],
  exports: [MessagingService],
})
export class MessagingModule {}
