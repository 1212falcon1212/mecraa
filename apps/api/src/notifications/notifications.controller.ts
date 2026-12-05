import {
  Body,
  Controller,
  Get,
  HttpCode,
  Post,
  Put,
  Query,
  UseGuards,
} from '@nestjs/common';
import { AccessTokenGuard } from '../auth/access-token.guard.js';
import type { AuthContext } from '../auth/auth-context.js';
import { CurrentAuth } from '../auth/current-auth.decorator.js';
import {
  NOTIFICATION_PAGE_DEFAULT,
  NotificationListQueryDto,
  type NotificationPageDto,
  type NotificationPreferencesDto,
  UpdateNotificationPreferencesDto,
  type UnreadCountDto,
} from './dto/notifications.dto.js';
import { NotificationsService } from './notifications.service.js';
import { PushService } from './push.service.js';

@Controller('notifications')
@UseGuards(AccessTokenGuard)
export class NotificationsController {
  constructor(
    private readonly notifications: NotificationsService,
    private readonly push: PushService,
  ) {}

  @Get()
  list(
    @CurrentAuth() auth: AuthContext,
    @Query() query: NotificationListQueryDto,
  ): Promise<NotificationPageDto> {
    return this.notifications.list(
      auth.userId,
      query.limit ?? NOTIFICATION_PAGE_DEFAULT,
      query.cursor,
    );
  }

  @Get('unread-count')
  async unreadCount(@CurrentAuth() auth: AuthContext): Promise<UnreadCountDto> {
    return { count: await this.notifications.unreadCount(auth.userId) };
  }

  /** Marks all of the caller's notifications as read. */
  @Post('read')
  @HttpCode(204)
  markRead(@CurrentAuth() auth: AuthContext): Promise<void> {
    return this.notifications.markRead(auth.userId);
  }

  /** Which kinds of push the caller wants. */
  @Get('preferences')
  preferences(
    @CurrentAuth() auth: AuthContext,
  ): Promise<NotificationPreferencesDto> {
    return this.push.get(auth.userId);
  }

  /** Changes the kinds that are named and leaves the rest. */
  @Put('preferences')
  setPreferences(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: UpdateNotificationPreferencesDto,
  ): Promise<NotificationPreferencesDto> {
    return this.push.set(auth.userId, dto);
  }
}
