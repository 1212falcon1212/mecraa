import { existsSync } from 'node:fs';
import { mkdtemp, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { HttpException } from '@nestjs/common';
import sharp from 'sharp';
import type { Repository } from 'typeorm';
import type { MediaAsset } from './media-asset.entity.js';
import { MediaService } from './media.service.js';
import { InMemoryMediaStorage } from './storage/media-storage.js';
import {
  type TranscodedVideo,
  type VideoInfo,
  VideoProcessor,
} from './video/video-processor.js';

/** Stands in for ffmpeg: "transcodes" by writing a small file and a poster. */
class FakeVideoProcessor extends VideoProcessor {
  durationMs = 4000;
  failProbe = false;
  failTranscode = false;

  probe(): Promise<VideoInfo> {
    return this.failProbe
      ? Promise.reject(new Error('not a video'))
      : Promise.resolve({ durationMs: this.durationMs });
  }

  async transcode(_: string, outputDir: string): Promise<TranscodedVideo> {
    if (this.failTranscode) {
      throw new Error('boom');
    }
    const videoPath = join(outputDir, 'video.mp4');
    const posterPath = join(outputDir, 'poster.jpg');
    await writeFile(videoPath, Buffer.from('transcoded'));
    await sharp({
      create: { width: 72, height: 128, channels: 3, background: '#112233' },
    })
      .jpeg()
      .toFile(posterPath);
    return { videoPath, posterPath };
  }
}

describe('MediaService.uploadPhoto', () => {
  const save = vi.fn();
  const create = vi.fn((values: Partial<MediaAsset>) => values);
  let storage: InMemoryMediaStorage;
  let service: MediaService;
  let jpeg: Buffer;

  beforeAll(async () => {
    jpeg = await sharp({
      create: { width: 64, height: 48, channels: 3, background: '#336699' },
    })
      .jpeg()
      .toBuffer();
  });

  beforeEach(() => {
    vi.clearAllMocks();
    storage = new InMemoryMediaStorage();
    service = new MediaService(
      { save, create } as unknown as Repository<MediaAsset>,
      storage,
      new FakeVideoProcessor(),
    );
  });

  it('stores the processed photo and records it for the owner', async () => {
    save.mockImplementation((asset: MediaAsset) =>
      Promise.resolve(Object.assign(asset, { id: 'asset-1' })),
    );

    const asset = await service.uploadPhoto('user-1', jpeg);

    expect(asset).toMatchObject({
      id: 'asset-1',
      ownerId: 'user-1',
      kind: 'photo',
      mimeType: 'image/jpeg',
      width: 64,
      height: 48,
    });
    expect(asset.storageKey).toMatch(
      /^photos\/\d{4}\/\d{2}\/[0-9a-f-]{36}\.jpg$/,
    );
    const stored = storage.objects.get(asset.storageKey);
    expect(stored?.contentType).toBe('image/jpeg');
    expect(asset.byteSize).toBe(stored?.body.length);
    expect(service.toResponse(asset)).toEqual({
      id: 'asset-1',
      kind: 'photo',
      status: 'ready',
      url: `memory://media/${asset.storageKey}`,
      posterUrl: null,
      width: 64,
      height: 48,
      durationMs: null,
    });
  });

  it('rejects a request without a file', async () => {
    const error = await service
      .uploadPhoto('user-1', undefined)
      .catch((e: unknown) => e);

    expect(error).toBeInstanceOf(HttpException);
    expect((error as HttpException).getResponse()).toMatchObject({
      code: 'photo_missing',
    });
    expect(storage.objects.size).toBe(0);
  });

  it('removes the stored object when the record cannot be saved', async () => {
    save.mockRejectedValue(new Error('database is down'));

    await expect(service.uploadPhoto('user-1', jpeg)).rejects.toThrow(
      'database is down',
    );

    expect(storage.objects.size).toBe(0);
  });

  it('stores a profile photo as an avatar under its own prefix', async () => {
    save.mockImplementation((asset: MediaAsset) =>
      Promise.resolve(Object.assign(asset, { id: 'asset-2' })),
    );

    const asset = await service.uploadAvatar('user-1', jpeg);

    expect(asset).toMatchObject({ kind: 'avatar', width: 480, height: 720 });
    expect(asset.storageKey).toMatch(/^avatars\/\d{4}\/\d{2}\/.+\.jpg$/);
    expect(storage.objects.has(asset.storageKey)).toBe(true);
  });
});

describe('MediaService.remove', () => {
  const findOneBy = vi.fn();
  const remove = vi.fn();
  let storage: InMemoryMediaStorage;
  let service: MediaService;

  beforeEach(() => {
    vi.resetAllMocks();
    storage = new InMemoryMediaStorage();
    service = new MediaService(
      { findOneBy, delete: remove } as unknown as Repository<MediaAsset>,
      storage,
      new FakeVideoProcessor(),
    );
  });

  it('deletes the record and the stored object', async () => {
    await storage.put('avatars/a.jpg', Buffer.from('x'), 'image/jpeg');
    findOneBy.mockResolvedValue({ id: 'asset-1', storageKey: 'avatars/a.jpg' });

    await service.remove('asset-1');

    expect(remove).toHaveBeenCalledWith({ id: 'asset-1' });
    expect(storage.objects.size).toBe(0);
  });

  it('ignores an asset that does not exist', async () => {
    findOneBy.mockResolvedValue(null);

    await service.remove('missing');

    expect(remove).not.toHaveBeenCalled();
  });
});

describe('MediaService.uploadVideo', () => {
  const save = vi.fn((asset: MediaAsset) =>
    Promise.resolve(Object.assign(asset, { id: 'video-1' })),
  );
  const create = vi.fn((values: Partial<MediaAsset>) => values);
  const update = vi.fn(() => Promise.resolve());
  let storage: InMemoryMediaStorage;
  let processor: FakeVideoProcessor;
  let service: MediaService;
  let inputPath: string;

  const code = (error: unknown) =>
    ((error as HttpException).getResponse() as { code: string }).code;

  beforeEach(async () => {
    vi.clearAllMocks();
    storage = new InMemoryMediaStorage();
    processor = new FakeVideoProcessor();
    service = new MediaService(
      { save, create, update } as unknown as Repository<MediaAsset>,
      storage,
      processor,
    );
    inputPath = join(await mkdtemp(join(tmpdir(), 'mecraa-spec-')), 'in.mov');
    await writeFile(inputPath, Buffer.from('raw upload'));
  });

  it('answers with a processing asset and finishes in the background', async () => {
    const asset = await service.uploadVideo('user-1', inputPath);

    expect(asset).toMatchObject({
      id: 'video-1',
      ownerId: 'user-1',
      kind: 'video',
      status: 'processing',
      durationMs: 4000,
    });
    expect(asset.storageKey).toMatch(
      /^videos\/\d{4}\/\d{2}\/[0-9a-f-]{36}\.mp4$/,
    );
    expect(service.toResponse(asset)).toMatchObject({
      kind: 'video',
      status: 'processing',
      url: null,
      posterUrl: null,
    });

    await service.idle();

    expect(update).toHaveBeenCalledWith(
      { id: 'video-1' },
      { status: 'ready', width: 72, height: 128, byteSize: 10 },
    );
    expect(storage.objects.get(asset.storageKey)?.contentType).toBe(
      'video/mp4',
    );
    expect(storage.objects.get(asset.posterKey!)?.contentType).toBe(
      'image/jpeg',
    );
    // The upload itself is not kept.
    expect(existsSync(inputPath)).toBe(false);
  });

  it('marks the asset failed when transcoding fails', async () => {
    processor.failTranscode = true;

    await service.uploadVideo('user-1', inputPath);
    await service.idle();

    expect(update).toHaveBeenCalledWith(
      { id: 'video-1' },
      { status: 'failed' },
    );
    expect(storage.objects.size).toBe(0);
    expect(existsSync(inputPath)).toBe(false);
  });

  it('rejects a file that is not a video', async () => {
    processor.failProbe = true;

    const error = await service
      .uploadVideo('user-1', inputPath)
      .catch((e: unknown) => e);

    expect(code(error)).toBe('video_unsupported');
    expect(save).not.toHaveBeenCalled();
    expect(existsSync(inputPath)).toBe(false);
  });

  it('rejects a video longer than a minute', async () => {
    processor.durationMs = 61_000;

    const error = await service
      .uploadVideo('user-1', inputPath)
      .catch((e: unknown) => e);

    expect(code(error)).toBe('video_too_long');
    expect(save).not.toHaveBeenCalled();
  });

  it('accepts a recording that is a fraction over a minute', async () => {
    processor.durationMs = 60_300;

    await expect(
      service.uploadVideo('user-1', inputPath),
    ).resolves.toMatchObject({ status: 'processing' });
    await service.idle();
  });

  it('asks for the file when none was sent', async () => {
    const error = await service
      .uploadVideo('user-1', undefined)
      .catch((e: unknown) => e);

    expect(code(error)).toBe('video_missing');
  });
});
