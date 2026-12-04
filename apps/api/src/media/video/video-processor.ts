export const MAX_VIDEO_BYTES = 100 * 1024 * 1024;
export const MAX_VIDEO_SECONDS = 60;
/** Shorter edge of a stored video, in pixels. */
export const VIDEO_SHORT_EDGE = 720;

export interface VideoInfo {
  durationMs: number;
}

export interface TranscodedVideo {
  /** MP4 (H.264, AAC) that players can start before it is fully loaded. */
  videoPath: string;
  /** JPEG of the first frame. */
  posterPath: string;
}

/**
 * Turns an uploaded video into the one format the apps play. The API runs
 * ffmpeg itself today; a managed video service can take its place by
 * providing another implementation.
 */
export abstract class VideoProcessor {
  /** Reads the file's length. Rejects when the file is not a video. */
  abstract probe(inputPath: string): Promise<VideoInfo>;

  /** Writes the stored video and its poster into `outputDir`. */
  abstract transcode(
    inputPath: string,
    outputDir: string,
  ): Promise<TranscodedVideo>;
}
