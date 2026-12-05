import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { RealtimeModule } from '../realtime/realtime.module.js';
import { UsersModule } from '../users/users.module.js';
import { Notification, NotificationActor } from './notification.entities.js';
import { NotificationsController } from './notifications.controller.js';
import { NotificationsService } from './notifications.service.js';

/**
 * Sits below the modules whose actions it reports (network, engagement,
 * messaging); they call it, it never calls them.
 */
@Module({
  imports: [
    TypeOrmModule.forFeature([Notification, NotificationActor]),
    UsersModule,
    RealtimeModule,
  ],
  controllers: [NotificationsController],
  providers: [NotificationsService],
  exports: [NotificationsService],
})
export class NotificationsModule {}
