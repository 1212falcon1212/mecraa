import sharp, { type ResizeOptions } from 'sharp';
import { mediaError } from './media.errors.js';

export const MAX_PHOTO_BYTES = 10 * 1024 * 1024;
/** Longest edge of a stored photo, in pixels. */
export const MAX_PHOTO_EDGE = 2048;
/** Stored size of a profile photo: the 2:3 card the app shows avatars in. */
export const AVATAR_WIDTH = 480;
export const AVATAR_HEIGHT = 720;
const MAX_INPUT_PIXELS = 50_000_000;
const ACCEPTED_FORMATS = new Set(['jpeg', 'png', 'webp']);

export interface ProcessedPhoto {
  body: Buffer;
  mimeType: 'image/jpeg';
  width: number;
  height: number;
}

/**
 * Re-encodes an uploaded photo. The result carries no metadata: phone photos
 * embed GPS coordinates in EXIF, and raw positions are never stored. The
 * format is decided from the bytes, not from the name or type the client sent.
 */
export function processPhoto(input: Buffer): Promise<ProcessedPhoto> {
  return encode(input, {
    width: MAX_PHOTO_EDGE,
    height: MAX_PHOTO_EDGE,
    fit: 'inside',
    withoutEnlargement: true,
  });
}

/**
 * Like [processPhoto], but the result is always the avatar card: the photo
 * is scaled to cover it and whatever falls outside the centre is cut off.
 */
export function processAvatar(input: Buffer): Promise<ProcessedPhoto> {
  return encode(input, {
    width: AVATAR_WIDTH,
    height: AVATAR_HEIGHT,
    fit: 'cover',
    position: 'centre',
  });
}

async function encode(
  input: Buffer,
  resize: ResizeOptions,
): Promise<ProcessedPhoto> {
  try {
    const image = sharp(input, {
      failOn: 'error',
      limitInputPixels: MAX_INPUT_PIXELS,
    });
    const { format } = await image.metadata();
    if (!ACCEPTED_FORMATS.has(format)) {
      throw unsupported();
    }

    const { data, info } = await image
      // Applies the EXIF orientation before the metadata is dropped.
      .rotate()
      .flatten({ background: '#ffffff' })
      .resize(resize)
      .jpeg({ quality: 85, mozjpeg: true })
      .toBuffer({ resolveWithObject: true });

    return {
      body: data,
      mimeType: 'image/jpeg',
      width: info.width,
      height: info.height,
    };
  } catch {
    // Unreadable, truncated or oversized input all end up here.
    throw unsupported();
  }
}

function unsupported() {
  return mediaError(
    415,
    'photo_unsupported',
    'The file is not a supported photo (JPEG, PNG or WebP)',
  );
}
