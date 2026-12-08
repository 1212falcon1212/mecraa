import {
  Body,
  Controller,
  Delete,
  HttpCode,
  HttpStatus,
  Post,
  Put,
  UseGuards,
} from '@nestjs/common';
import { AccessTokenGuard } from './access-token.guard.js';
import type { AuthContext } from './auth-context.js';
import { AuthService } from './auth.service.js';
import { CurrentAuth } from './current-auth.decorator.js';
import type {
  OtpRequestedDto,
  SessionDto,
  TokensDto,
} from './dto/auth-responses.dto.js';
import { LoginDto } from './dto/login.dto.js';
import { ResetPasswordDto, SetPasswordDto } from './dto/password.dto.js';
import { PushTokenDto } from './dto/push-token.dto.js';
import { RefreshDto } from './dto/refresh.dto.js';
import { RequestOtpDto } from './dto/request-otp.dto.js';
import { VerifyOtpDto } from './dto/verify-otp.dto.js';
import { SessionService } from './session.service.js';

@Controller('auth')
export class AuthController {
  constructor(
    private readonly authService: AuthService,
    private readonly sessions: SessionService,
  ) {}

  @Post('otp/request')
  @HttpCode(HttpStatus.OK)
  requestOtp(@Body() dto: RequestOtpDto): Promise<OtpRequestedDto> {
    return this.authService.requestOtp(dto.phone, dto.purpose);
  }

  @Post('otp/verify')
  @HttpCode(HttpStatus.OK)
  verifyOtp(@Body() dto: VerifyOtpDto): Promise<SessionDto> {
    return this.authService.verifyOtp(dto);
  }

  @Post('login')
  @HttpCode(HttpStatus.OK)
  login(@Body() dto: LoginDto): Promise<SessionDto> {
    return this.authService.login(dto);
  }

  /** A forgotten password: the phone number's code stands in for it. */
  @Post('password/reset')
  @HttpCode(HttpStatus.OK)
  resetPassword(@Body() dto: ResetPasswordDto): Promise<SessionDto> {
    return this.authService.resetPassword(dto);
  }

  @Put('password')
  @UseGuards(AccessTokenGuard)
  @HttpCode(HttpStatus.NO_CONTENT)
  setPassword(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: SetPasswordDto,
  ): Promise<void> {
    return this.authService.setPassword(auth.userId, auth.deviceId, dto);
  }

  @Post('refresh')
  @HttpCode(HttpStatus.OK)
  refresh(@Body() dto: RefreshDto): Promise<TokensDto> {
    return this.authService.refresh(dto.refreshToken);
  }

  @Post('logout')
  @UseGuards(AccessTokenGuard)
  @HttpCode(HttpStatus.NO_CONTENT)
  logout(@CurrentAuth() auth: AuthContext): Promise<void> {
    return this.authService.logout(auth.deviceId);
  }

  /** Tells the API where pushes for this session go. */
  @Put('push-token')
  @UseGuards(AccessTokenGuard)
  @HttpCode(HttpStatus.NO_CONTENT)
  setPushToken(
    @CurrentAuth() auth: AuthContext,
    @Body() dto: PushTokenDto,
  ): Promise<void> {
    return this.sessions.setPushToken(auth.deviceId, dto.token);
  }

  /** Stops pushes to this session, which stays signed in. */
  @Delete('push-token')
  @UseGuards(AccessTokenGuard)
  @HttpCode(HttpStatus.NO_CONTENT)
  removePushToken(@CurrentAuth() auth: AuthContext): Promise<void> {
    return this.sessions.setPushToken(auth.deviceId, null);
  }
}
