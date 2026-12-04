import { spawnSync } from 'node:child_process';
import { mkdtemp, rm, stat, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import ffmpegStatic from 'ffmpeg-static';
import sharp from 'sharp';
import {
  FfmpegVideoProcessor,
  parseDurationMs,
} from './ffmpeg-video-processor.js';

const ffmpeg = ffmpegStatic as unknown as string;

describe('parseDurationMs', () => {
  it('reads the duration ffmpeg prints', () => {
    expect(parseDurationMs('  Duration: 00:01:02.50, start: 0.0')).toBe(62_500);
    expect(parseDurationMs('  Duration: 00:00:07.04, start: 0.0')).toBe(7040);
  });

  it('is null when there is none', () => {
    expect(parseDurationMs('Duration: N/A, bitrate: N/A')).toBeNull();
  });
});

describe('FfmpegVideoProcessor', () => {
  const processor = new FfmpegVideoProcessor();
  let dir: string;
  let landscape: string;

  beforeAll(async () => {
    dir = await mkdtemp(join(tmpdir(), 'mecraa-ffmpeg-spec-'));
    landscape = join(dir, 'landscape.mov');
    // Two seconds of a 1920x1080 test pattern with a tone and a location tag.
    const made = spawnSync(ffmpeg, [
      '-y',
      '-f',
      'lavfi',
      '-i',
      'testsrc=duration=2:size=1920x1080:rate=10',
      '-f',
      'lavfi',
      '-i',
      'sine=frequency=440:duration=2',
      '-metadata',
      'location=+40.9903+029.0290/',
      '-pix_fmt',
      'yuv420p',
      landscape,
    ]);
    expect(made.status).toBe(0);
  }, 60_000);

  afterAll(() => rm(dir, { recursive: true, force: true }));

  it('reads the length of a video', async () => {
    const { durationMs } = await processor.probe(landscape);

    expect(durationMs).toBeGreaterThan(1900);
    expect(durationMs).toBeLessThan(2200);
  });

  it('rejects a file that is not a video', async () => {
    const text = join(dir, 'note.mp4');
    await writeFile(text, 'not a video at all');

    await expect(processor.probe(text)).rejects.toThrow();
  });

  it('writes a 720p H.264 video without metadata and a poster', async () => {
    const outputDir = await mkdtemp(join(dir, 'out-'));

    const { videoPath, posterPath } = await processor.transcode(
      landscape,
      outputDir,
    );

    const description = spawnSync(ffmpeg, [
      '-hide_banner',
      '-i',
      videoPath,
    ]).stderr.toString();
    expect(description).toMatch(/Video: h264/);
    expect(description).toMatch(/Audio: aac/);
    expect(description).toMatch(/1280x720/);
    expect(description).not.toMatch(/location/i);
    expect((await stat(videoPath)).size).toBeGreaterThan(0);
    const poster = await sharp(posterPath).metadata();
    expect([poster.format, poster.width, poster.height]).toEqual([
      'jpeg',
      1280,
      720,
    ]);
  }, 60_000);
});
