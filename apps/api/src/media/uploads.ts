import { tmpdir } from 'node:os';
import { join } from 'node:path';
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
import { MAX_VIDEO_BYTES } from './video/video-processor.js';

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

/** The part of multer's file on disk a video endpoint reads. */
export interface UploadedVideo {
  path: string;
}

@Catch(PayloadTooLargeException)
export class VideoTooLargeFilter implements ExceptionFilter {
  catch(_: PayloadTooLargeException, host: ArgumentsHost): void {
    host.switchToHttp().getResponse<Response>().status(413).json({
      statusCode: 413,
      code: 'video_too_large',
      message: 'The video is larger than 100 MB',
    });
  }
}

/**
 * Reads a multipart upload whose video is the `file` field. Videos are
 * written to a temporary file instead of being held in memory.
 */
export function videoUploadInterceptor(): Type<NestInterceptor> {
  return FileInterceptor('file', {
    dest: join(tmpdir(), 'mecraa-uploads'),
    limits: { fileSize: MAX_VIDEO_BYTES, files: 1 },
  });
}
