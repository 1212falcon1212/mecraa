import { spawn } from 'node:child_process';
import { join } from 'node:path';
import ffmpegStatic from 'ffmpeg-static';
import {
  type TranscodedVideo,
  type VideoInfo,
  VideoProcessor,
  MAX_VIDEO_SECONDS,
  VIDEO_SHORT_EDGE,
} from './video-processor.js';

/** Output of a finished ffmpeg run. ffmpeg reports on stderr. */
interface FfmpegResult {
  code: number | null;
  stderr: string;
}

const STDERR_LIMIT = 64 * 1024;

// The package is CommonJS and exports the path itself; its typings describe
// that as a default export, which Node's ESM resolution reads differently.
const ffmpegPath = ffmpegStatic as unknown as string | null;

/** Runs the ffmpeg binary that ships with the `ffmpeg-static` package. */
export class FfmpegVideoProcessor extends VideoProcessor {
  async probe(inputPath: string): Promise<VideoInfo> {
    // Without an output ffmpeg describes the input and exits with an error.
    const { stderr } = await run(['-hide_banner', '-i', inputPath]);
    const durationMs = parseDurationMs(stderr);
    if (durationMs === null || !/Stream #.*Video:/.test(stderr)) {
      throw new Error('Not a video file');
    }
    return { durationMs };
  }

  async transcode(
    inputPath: string,
    outputDir: string,
  ): Promise<TranscodedVideo> {
    const videoPath = join(outputDir, 'video.mp4');
    const posterPath = join(outputDir, 'poster.jpg');
    const edge = VIDEO_SHORT_EDGE;
    // The shorter edge becomes at most 720 px; the other follows, kept even.
    const scale =
      `scale='if(gt(iw,ih),-2,min(${edge},iw))'` +
      `:'if(gt(iw,ih),min(${edge},ih),-2)'`;
    await runOrThrow([
      '-hide_banner',
      '-y',
      '-i',
      inputPath,
      '-t',
      String(MAX_VIDEO_SECONDS),
      '-vf',
      `${scale},format=yuv420p`,
      '-c:v',
      'libx264',
      '-preset',
      'veryfast',
      '-crf',
      '23',
      '-c:a',
      'aac',
      '-b:a',
      '128k',
      // Drops location and device tags the phone wrote into the file.
      '-map_metadata',
      '-1',
      '-movflags',
      '+faststart',
      videoPath,
    ]);
    await runOrThrow([
      '-hide_banner',
      '-y',
      '-i',
      videoPath,
      '-frames:v',
      '1',
      '-q:v',
      '3',
      posterPath,
    ]);
    return { videoPath, posterPath };
  }
}

/** Reads `Duration: 00:00:12.34` from ffmpeg's description of a file. */
export function parseDurationMs(output: string): number | null {
  const match = /Duration: (\d+):(\d{2}):(\d{2})\.(\d{1,3})/.exec(output);
  if (!match) {
    return null;
  }
  const [, hours, minutes, seconds, fraction] = match;
  return (
    (Number(hours) * 3600 + Number(minutes) * 60 + Number(seconds)) * 1000 +
    Math.round(Number(`0.${fraction}`) * 1000)
  );
}

function run(args: string[]): Promise<FfmpegResult> {
  return new Promise((resolve, reject) => {
    if (ffmpegPath === null) {
      reject(new Error('ffmpeg is not available on this platform'));
      return;
    }
    const child = spawn(ffmpegPath, args, {
      stdio: ['ignore', 'ignore', 'pipe'],
    });
    let stderr = '';
    child.stderr.on('data', (chunk: Buffer) => {
      // Only the end matters for errors; the start for the description.
      if (stderr.length < STDERR_LIMIT) {
        stderr += chunk.toString('utf8');
      }
    });
    child.on('error', reject);
    child.on('close', (code) => resolve({ code, stderr }));
  });
}

async function runOrThrow(args: string[]): Promise<void> {
  const { code, stderr } = await run(args);
  if (code !== 0) {
    throw new Error(`ffmpeg exited with ${code}: ${stderr.slice(-500)}`);
  }
}
