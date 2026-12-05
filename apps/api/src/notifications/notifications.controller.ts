import {
  Controller,
  Get,
  HttpCode,
  Post,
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
  type UnreadCountDto,
} from './dto/notifications.dto.js';
import { NotificationsService } from './notifications.service.js';

@Controller('notifications')
@UseGuards(AccessTokenGuard)
export class NotificationsController {
  constructor(private readonly notifications: NotificationsService) {}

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
}
