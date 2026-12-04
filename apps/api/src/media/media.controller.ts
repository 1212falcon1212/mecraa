import {
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Post,
  UploadedFile,
  UseFilters,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { AccessTokenGuard } from '../auth/access-token.guard.js';
import type { AuthContext } from '../auth/auth-context.js';
import { CurrentAuth } from '../auth/current-auth.decorator.js';
import type { MediaResponseDto } from './dto/media-response.dto.js';
import { MediaService } from './media.service.js';
import { mediaError } from './media.errors.js';
import {
  PhotoTooLargeFilter,
  photoUploadInterceptor,
  type UploadedPhoto,
  type UploadedVideo,
  VideoTooLargeFilter,
  videoUploadInterceptor,
} from './uploads.js';

@Controller('media')
@UseGuards(AccessTokenGuard)
export class MediaController {
  constructor(private readonly media: MediaService) {}

  /** Multipart upload; the photo is the `file` field. */
  @Post('photos')
  @UseFilters(PhotoTooLargeFilter)
  @UseInterceptors(photoUploadInterceptor())
  async uploadPhoto(
    @CurrentAuth() auth: AuthContext,
    @UploadedFile() file: UploadedPhoto | undefined,
  ): Promise<MediaResponseDto> {
    const asset = await this.media.uploadPhoto(auth.userId, file?.buffer);
    return this.media.toResponse(asset);
  }

  /**
   * Multipart upload; the video is the `file` field. Answers at once with a
   * `processing` asset; ask `GET /media/:id` until it is `ready`.
   */
  @Post('videos')
  @UseFilters(VideoTooLargeFilter)
  @UseInterceptors(videoUploadInterceptor())
  async uploadVideo(
    @CurrentAuth() auth: AuthContext,
    @UploadedFile() file: UploadedVideo | undefined,
  ): Promise<MediaResponseDto> {
    const asset = await this.media.uploadVideo(auth.userId, file?.path);
    return this.media.toResponse(asset);
  }

  /** The caller's own upload, e.g. to see whether a video is ready. */
  @Get(':id')
  async findOne(
    @CurrentAuth() auth: AuthContext,
    @Param(
      'id',
      new ParseUUIDPipe({
        exceptionFactory: () =>
          mediaError(404, 'media_not_found', 'Media not found'),
      }),
    )
    id: string,
  ): Promise<MediaResponseDto> {
    return this.media.toResponse(
      await this.media.requireOwned(id, auth.userId),
    );
  }
}
