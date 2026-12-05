import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { RealtimeModule } from '../realtime/realtime.module.js';
import { UsersModule } from '../users/users.module.js';
import { Notification, NotificationActor } from './notification.entities.js';
import { NotificationsController } from './notifications.controller.js';
import { NotificationPreference } from './notification-preference.entity.js';
import { NotificationsService } from './notifications.service.js';
import { PushService } from './push.service.js';
import { LogPushSender, PushSender } from './push/push-sender.js';

/**
 * Sits below the modules whose actions it reports (network, engagement,
 * messaging); they call it, it never calls them.
 */
@Module({
  imports: [
    TypeOrmModule.forFeature([
      Notification,
      NotificationActor,
      NotificationPreference,
    ]),
    UsersModule,
    RealtimeModule,
  ],
  controllers: [NotificationsController],
  providers: [
    NotificationsService,
    PushService,
    // Until the FCM sender is configured, pushes are only logged.
    { provide: PushSender, useClass: LogPushSender },
  ],
  exports: [NotificationsService, PushService],
})
export class NotificationsModule {}
