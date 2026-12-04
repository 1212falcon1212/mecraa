import { Body, Controller, Get, Put, UseGuards } from '@nestjs/common';
import { IsBoolean } from 'class-validator';
import { AccessTokenGuard } from '../auth/access-token.guard.js';
import type { AuthContext } from '../auth/auth-context.js';
import { CurrentAuth } from '../auth/current-auth.decorator.js';
import {
  type PresenceResponseDto,
  PresenceService,
} from './presence.service.js';

export class SetPresenceDto {
  @IsBoolean()
  visible: boolean;
}

@Controller('presence')
@UseGuards(AccessTokenGuard)
export class PresenceController {
  constructor(private readonly presence: PresenceService) {}

  /** The caller's setting and their connections who are online now. */
  @Get()
  overview(@CurrentAuth() auth: AuthContext): Promise<PresenceResponseDto> {
    return this.presence.overview(auth.userId);
  }

  /** Shows or hides the caller's own presence. */
  @Put()
  async setVisible(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: SetPresenceDto,
  ): Promise<PresenceResponseDto> {
    await this.presence.setVisible(auth.userId, dto.visible);
    return this.presence.overview(auth.userId);
  }
}
