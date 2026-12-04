import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  UseGuards,
} from '@nestjs/common';
import { AccessTokenGuard } from '../auth/access-token.guard.js';
import type { AuthContext } from '../auth/auth-context.js';
import { CurrentAuth } from '../auth/current-auth.decorator.js';
import type { UserSummaryDto } from '../users/dto/user-summary.dto.js';
import {
  ConnectionRequestDto,
  type ConnectionStateDto,
  type IncomingRequestDto,
} from './dto/network.dto.js';
import { networkError } from './network.errors.js';
import { NetworkService } from './network.service.js';

const requestId = () =>
  new ParseUUIDPipe({
    exceptionFactory: () =>
      networkError(404, 'request_not_found', 'Request not found'),
  });
const userId = () =>
  new ParseUUIDPipe({
    exceptionFactory: () =>
      networkError(404, 'user_not_found', 'User not found'),
  });

@Controller('network')
@UseGuards(AccessTokenGuard)
export class NetworkController {
  constructor(private readonly network: NetworkService) {}

  @Get('connections')
  list(@CurrentAuth() auth: AuthContext): Promise<UserSummaryDto[]> {
    return this.network.list(auth.userId);
  }

  @Delete('connections/:userId')
  @HttpCode(204)
  disconnect(
    @CurrentAuth() auth: AuthContext,
    @Param('userId', userId()) other: string,
  ): Promise<void> {
    return this.network.disconnect(auth.userId, other);
  }

  @Get('status/:userId')
  state(
    @CurrentAuth() auth: AuthContext,
    @Param('userId', userId()) other: string,
  ): Promise<ConnectionStateDto> {
    return this.network.state(auth.userId, other);
  }

  /** Requests waiting for the caller's answer. */
  @Get('requests')
  incoming(@CurrentAuth() auth: AuthContext): Promise<IncomingRequestDto[]> {
    return this.network.incoming(auth.userId);
  }

  @Post('requests')
  @HttpCode(200)
  request(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: ConnectionRequestDto,
  ): Promise<ConnectionStateDto> {
    return this.network.request(auth.userId, dto.userId);
  }

  @Post('requests/:id/accept')
  @HttpCode(204)
  accept(
    @CurrentAuth() auth: AuthContext,
    @Param('id', requestId()) id: string,
  ): Promise<void> {
    return this.network.accept(auth.userId, id);
  }

  /** Declines a received request or withdraws a sent one. */
  @Delete('requests/:id')
  @HttpCode(204)
  remove(
    @CurrentAuth() auth: AuthContext,
    @Param('id', requestId()) id: string,
  ): Promise<void> {
    return this.network.removeRequest(auth.userId, id);
  }
}
