import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { TypeOrmModule } from '@nestjs/typeorm';
import { AuthModule } from './auth/auth.module.js';
import {
  ENV_FILE_PATH,
  EnvironmentVariables,
  validateEnv,
} from './config/env.validation.js';
import { buildTypeOrmOptions } from './config/typeorm.config.js';
import { EngagementModule } from './engagement/engagement.module.js';
import { FeedModule } from './feed/feed.module.js';
import { GeoModule } from './geo/geo.module.js';
import { HealthModule } from './health/health.module.js';
import { MessagingModule } from './messaging/messaging.module.js';
import { MediaModule } from './media/media.module.js';
import { NotificationsModule } from './notifications/notifications.module.js';
import { NetworkModule } from './network/network.module.js';
import { PostsModule } from './posts/posts.module.js';
import { SearchModule } from './search/search.module.js';
import { StoriesModule } from './stories/stories.module.js';
import { UsersModule } from './users/users.module.js';

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      envFilePath: ENV_FILE_PATH,
      validate: validateEnv,
    }),
    TypeOrmModule.forRootAsync({
      inject: [ConfigService],
      useFactory: (config: ConfigService<EnvironmentVariables, true>) => ({
        ...buildTypeOrmOptions({
          POSTGRES_HOST: config.get('POSTGRES_HOST', { infer: true }),
          POSTGRES_PORT: config.get('POSTGRES_PORT', { infer: true }),
          POSTGRES_USER: config.get('POSTGRES_USER', { infer: true }),
          POSTGRES_PASSWORD: config.get('POSTGRES_PASSWORD', { infer: true }),
          POSTGRES_DB: config.get('POSTGRES_DB', { infer: true }),
        }),
        autoLoadEntities: true,
      }),
    }),
    HealthModule,
    AuthModule,
    GeoModule,
    UsersModule,
    MediaModule,
    NotificationsModule,
    NetworkModule,
    EngagementModule,
    PostsModule,
    StoriesModule,
    FeedModule,
    MessagingModule,
    SearchModule,
  ],
})
export class AppModule {}
