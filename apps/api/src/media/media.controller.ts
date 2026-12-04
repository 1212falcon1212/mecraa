import {
  Controller,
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
import {
  PhotoTooLargeFilter,
  photoUploadInterceptor,
  type UploadedPhoto,
} from './photo-upload.js';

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
}
