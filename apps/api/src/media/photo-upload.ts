import {
  type ArgumentsHost,
  Catch,
  type ExceptionFilter,
  PayloadTooLargeException,
  type NestInterceptor,
  type Type,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import type { Response } from 'express';
import { MAX_PHOTO_BYTES } from './photo-processor.js';

/** The part of multer's in-memory file a photo endpoint reads. */
export interface UploadedPhoto {
  buffer: Buffer;
}

/** Gives the upload size limit the same error body as every other error. */
@Catch(PayloadTooLargeException)
export class PhotoTooLargeFilter implements ExceptionFilter {
  catch(_: PayloadTooLargeException, host: ArgumentsHost): void {
    host.switchToHttp().getResponse<Response>().status(413).json({
      statusCode: 413,
      code: 'photo_too_large',
      message: 'The photo is larger than 10 MB',
    });
  }
}

/** Reads a multipart upload whose photo is the `file` field. */
export function photoUploadInterceptor(): Type<NestInterceptor> {
  return FileInterceptor('file', {
    limits: { fileSize: MAX_PHOTO_BYTES, files: 1 },
  });
}
