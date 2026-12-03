import {
  type ArgumentsHost,
  Catch,
  Controller,
  type ExceptionFilter,
  PayloadTooLargeException,
  Post,
  UploadedFile,
  UseFilters,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import type { Response } from 'express';
import { AccessTokenGuard } from '../auth/access-token.guard.js';
import type { AuthContext } from '../auth/auth-context.js';
import { CurrentAuth } from '../auth/current-auth.decorator.js';
import type { MediaResponseDto } from './dto/media-response.dto.js';
import { MediaService } from './media.service.js';
import { MAX_PHOTO_BYTES } from './photo-processor.js';

/** The part of multer's in-memory file this controller reads. */
interface UploadedPhoto {
  buffer: Buffer;
}

/** Gives the upload size limit the same error body as every other error. */
@Catch(PayloadTooLargeException)
class PhotoTooLargeFilter implements ExceptionFilter {
  catch(_: PayloadTooLargeException, host: ArgumentsHost): void {
    host.switchToHttp().getResponse<Response>().status(413).json({
      statusCode: 413,
      code: 'photo_too_large',
      message: 'The photo is larger than 10 MB',
    });
  }
}

@Controller('media')
@UseGuards(AccessTokenGuard)
export class MediaController {
  constructor(private readonly media: MediaService) {}

  /** Multipart upload; the photo is the `file` field. */
  @Post('photos')
  @UseFilters(PhotoTooLargeFilter)
  @UseInterceptors(
    FileInterceptor('file', {
      limits: { fileSize: MAX_PHOTO_BYTES, files: 1 },
    }),
  )
  async uploadPhoto(
    @CurrentAuth() auth: AuthContext,
    @UploadedFile() file: UploadedPhoto | undefined,
  ): Promise<MediaResponseDto> {
    const asset = await this.media.uploadPhoto(auth.userId, file?.buffer);
    return this.media.toResponse(asset);
  }
}
