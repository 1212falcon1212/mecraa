import { Logger, Module } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { TypeOrmModule } from '@nestjs/typeorm';
import type { EnvironmentVariables } from '../config/env.validation.js';
import { MediaAsset } from './media-asset.entity.js';
import { MediaController } from './media.controller.js';
import { MediaService } from './media.service.js';
import { MediaStorage } from './storage/media-storage.js';
import { S3MediaStorage } from './storage/s3-media-storage.js';
import { FfmpegVideoProcessor } from './video/ffmpeg-video-processor.js';
import { VideoProcessor } from './video/video-processor.js';

@Module({
  imports: [TypeOrmModule.forFeature([MediaAsset])],
  controllers: [MediaController],
  providers: [
    MediaService,
    { provide: VideoProcessor, useClass: FfmpegVideoProcessor },
    {
      provide: MediaStorage,
      inject: [ConfigService],
      useFactory: async (config: ConfigService<EnvironmentVariables, true>) => {
        const storage = new S3MediaStorage({
          endpoint: config.get('S3_ENDPOINT', { infer: true }),
          region: config.get('S3_REGION', { infer: true }),
          bucket: config.get('S3_BUCKET', { infer: true }),
          accessKeyId: config.get('S3_ACCESS_KEY_ID', { infer: true }),
          secretAccessKey: config.get('S3_SECRET_ACCESS_KEY', { infer: true }),
          publicBaseUrl: config.get('MEDIA_PUBLIC_BASE_URL', { infer: true }),
        });
        if (config.get('NODE_ENV', { infer: true }) === 'development') {
          // A stopped storage container should not keep the API from
          // starting; uploads fail with a clear error until it is back.
          await storage.ensurePublicBucket().catch((error: unknown) => {
            new Logger('MediaStorage').warn(
              `Could not prepare the media bucket: ${String(error)}`,
            );
          });
        }
        return storage;
      },
    },
  ],
  exports: [MediaService],
})
export class MediaModule {}
