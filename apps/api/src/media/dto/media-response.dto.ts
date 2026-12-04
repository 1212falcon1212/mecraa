import type { MediaStatus } from '../media-asset.entity.js';

export class MediaResponseDto {
  id: string;
  kind: 'photo' | 'video';
  /** A video is `processing` until it has been transcoded. */
  status: MediaStatus;
  /** The photo, or the playable video. Null until a video is ready. */
  url: string | null;
  /** A video's still image. Null for photos and until the video is ready. */
  posterUrl: string | null;
  width: number;
  height: number;
  /** Videos only. */
  durationMs: number | null;
}
