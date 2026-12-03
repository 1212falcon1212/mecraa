import { Global, Module } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtModule } from '@nestjs/jwt';
import { TypeOrmModule } from '@nestjs/typeorm';
import type { EnvironmentVariables } from '../config/env.validation.js';
import { UsersModule } from '../users/users.module.js';
import { AccessTokenGuard } from './access-token.guard.js';
import { AuthController } from './auth.controller.js';
import { AuthService } from './auth.service.js';
import { Device } from './entities/device.entity.js';
import { OtpCode } from './entities/otp-code.entity.js';
import { OtpService } from './otp.service.js';
import { SessionService } from './session.service.js';
import { LogSmsSender, SmsSender } from './sms/sms-sender.js';

/**
 * Global so that any module can protect its routes with AccessTokenGuard
 * without importing AuthModule (which itself depends on UsersModule).
 */
@Global()
@Module({
  imports: [
    TypeOrmModule.forFeature([OtpCode, Device]),
    JwtModule.registerAsync({
      inject: [ConfigService],
      useFactory: (config: ConfigService<EnvironmentVariables, true>) => ({
        secret: config.get('JWT_SECRET', { infer: true }),
        signOptions: {
          expiresIn: config.get('ACCESS_TOKEN_TTL_SECONDS', { infer: true }),
        },
      }),
    }),
    UsersModule,
  ],
  controllers: [AuthController],
  providers: [
    AuthService,
    OtpService,
    SessionService,
    AccessTokenGuard,
    {
      provide: SmsSender,
      inject: [ConfigService],
      useFactory: (config: ConfigService<EnvironmentVariables, true>) => {
        if (config.get('NODE_ENV', { infer: true }) === 'production') {
          // LogSmsSender would write verification codes to the log and never
          // deliver them; refuse to run like that in production.
          throw new Error(
            'No SMS provider is configured; refusing to start in production',
          );
        }
        return new LogSmsSender();
      },
    },
  ],
  exports: [SessionService, AccessTokenGuard],
})
export class AuthModule {}
