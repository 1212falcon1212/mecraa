import { randomUUID } from 'node:crypto';
import { mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { Injectable, Logger, type OnModuleDestroy } from '@nestjs/common';
import sharp from 'sharp';
import { InjectRepository } from '@nestjs/typeorm';
import { In, IsNull, Repository } from 'typeorm';
import type { MediaResponseDto } from './dto/media-response.dto.js';
import { MediaAsset } from './media-asset.entity.js';
import { mediaError } from './media.errors.js';
import {
  processAvatar,
  processPhoto,
  type ProcessedPhoto,
} from './photo-processor.js';
import type { MediaKind } from './media-asset.entity.js';
import { MediaStorage } from './storage/media-storage.js';
import { MAX_VIDEO_SECONDS, VideoProcessor } from './video/video-processor.js';

/** Container rounding: a "60 second" recording is often a little longer. */
const VIDEO_LENGTH_TOLERANCE_MS = 500;

@Injectable()
export class MediaService implements OnModuleDestroy {
  private readonly logger = new Logger(MediaService.name);
  /** Videos being transcoded by this process. */
  private readonly running = new Set<Promise<void>>();

  constructor(
    @InjectRepository(MediaAsset)
    private readonly assets: Repository<MediaAsset>,
    private readonly storage: MediaStorage,
    private readonly videos: VideoProcessor,
  ) {}

  async onModuleDestroy(): Promise<void> {
    await this.idle();
  }

  /** Resolves once no video is being transcoded. */
  async idle(): Promise<void> {
    while (this.running.size > 0) {
      await Promise.all(this.running);
    }
  }

  /**
   * Records an uploaded video and starts transcoding it in the background.
   * The asset is `processing` until that is done. `inputPath` is a temporary
   * file this service now owns and removes.
   */
  async uploadVideo(
    ownerId: string,
    inputPath: string | undefined,
  ): Promise<MediaAsset> {
    if (inputPath === undefined) {
      throw mediaError(400, 'video_missing', 'Send the video as "file"');
    }
    let durationMs: number;
    try {
      ({ durationMs } = await this.videos.probe(inputPath));
    } catch {
      await rm(inputPath, { force: true });
      throw mediaError(415, 'video_unsupported', 'The file is not a video');
    }
    if (durationMs > MAX_VIDEO_SECONDS * 1000 + VIDEO_LENGTH_TOLERANCE_MS) {
      await rm(inputPath, { force: true });
      throw mediaError(
        422,
        'video_too_long',
        `The video is longer than ${MAX_VIDEO_SECONDS} seconds`,
      );
    }

    const base = `${storagePrefix('video')}/${randomUUID()}`;
    let asset: MediaAsset;
    try {
      asset = await this.assets.save(
        this.assets.create({
          ownerId,
          kind: 'video',
          status: 'processing',
          storageKey: `${base}.mp4`,
          posterKey: `${base}.jpg`,
          mimeType: 'video/mp4',
          durationMs,
          width: 0,
          height: 0,
          byteSize: 0,
        }),
      );
    } catch (error) {
      await rm(inputPath, { force: true });
      throw error;
    }

    const work = this.finishVideo(asset, inputPath).finally(() => {
      this.running.delete(work);
    });
    this.running.add(work);
    return asset;
  }

  /** Transcodes and stores the video; marks the asset ready or failed. */
  private async finishVideo(
    asset: MediaAsset,
    inputPath: string,
  ): Promise<void> {
    const workDir = await mkdtemp(join(tmpdir(), 'mecraa-video-'));
    try {
      const { videoPath, posterPath } = await this.videos.transcode(
        inputPath,
        workDir,
      );
      const [video, poster] = await Promise.all([
        readFile(videoPath),
        readFile(posterPath),
      ]);
      // The poster is a frame of the stored video, so it has its size.
      const { width, height } = await sharp(poster).metadata();
      await this.storage.put(asset.storageKey, video, 'video/mp4');
      await this.storage.put(asset.posterKey!, poster, 'image/jpeg');
      await this.assets.update(
        { id: asset.id },
        { status: 'ready', width, height, byteSize: video.length },
      );
    } catch (error) {
      this.logger.warn(`Video ${asset.id} failed: ${String(error)}`);
      await this.assets
        .update({ id: asset.id }, { status: 'failed' })
        .catch(() => undefined);
    } finally {
      await rm(workDir, { recursive: true, force: true });
      await rm(inputPath, { force: true });
    }
  }

  /** Processes an uploaded photo, stores it and records it for `ownerId`. */
  async uploadPhoto(
    ownerId: string,
    file: Buffer | undefined,
  ): Promise<MediaAsset> {
    return this.store(ownerId, 'photo', await processPhoto(required(file)));
  }

  /** Like [uploadPhoto], for a profile photo: cropped to the avatar card. */
  async uploadAvatar(
    ownerId: string,
    file: Buffer | undefined,
  ): Promise<MediaAsset> {
    return this.store(ownerId, 'avatar', await processAvatar(required(file)));
  }

  /** Removes the asset and its stored bytes. Unknown ids are ignored. */
  async remove(id: string): Promise<void> {
    const asset = await this.assets.findOneBy({ id });
    if (!asset) {
      return;
    }
    await this.assets.delete({ id });
    await this.discard(asset.storageKey);
    if (asset.posterKey) {
      await this.discard(asset.posterKey);
    }
  }

  private async store(
    ownerId: string,
    kind: MediaKind,
    photo: ProcessedPhoto,
  ): Promise<MediaAsset> {
    const storageKey = `${storagePrefix(kind)}/${randomUUID()}.jpg`;
    await this.storage.put(storageKey, photo.body, photo.mimeType);

    try {
      return await this.assets.save(
        this.assets.create({
          ownerId,
          kind,
          status: 'ready',
          posterKey: null,
          durationMs: null,
          storageKey,
          mimeType: photo.mimeType,
          width: photo.width,
          height: photo.height,
          byteSize: photo.body.length,
        }),
      );
    } catch (error) {
      // Do not leave an object behind that no row points to.
      await this.discard(storageKey);
      throw error;
    }
  }

  /** Deletes stored bytes; a failure is logged, never thrown. */
  private async discard(storageKey: string): Promise<void> {
    await this.storage.delete(storageKey).catch((cause: unknown) => {
      this.logger.warn(`Could not remove ${storageKey}: ${String(cause)}`);
    });
  }

  /**
   * The photo or video, if it exists and belongs to `ownerId`. Profile photos
   * are not found here, so they cannot be attached to a post.
   */
  findOwned(id: string, ownerId: string): Promise<MediaAsset | null> {
    return this.assets.findOneBy({
      id,
      ownerId,
      kind: In(['photo', 'video']),
    });
  }

  /**
   * Reserves a ready, unclaimed photo or video of `ownerId` for a message.
   * False when there is no such asset, or another request took it first.
   */
  async claim(id: string, ownerId: string): Promise<boolean> {
    const result = await this.assets.update(
      {
        id,
        ownerId,
        kind: In(['photo', 'video']),
        status: 'ready',
        claimedAt: IsNull(),
      },
      { claimedAt: () => 'now()' },
    );
    return result.affected === 1;
  }

  /** Undoes [claim] when the message was not sent after all. */
  async release(id: string): Promise<void> {
    await this.assets.update({ id }, { claimedAt: null });
  }

  /** The stored bytes of a photo or of a video. */
  async read(asset: MediaAsset): Promise<{ body: Buffer; mimeType: string }> {
    return {
      body: await this.storage.get(asset.storageKey),
      mimeType: asset.mimeType,
    };
  }

  /** Like [findOwned], for the owner asking how their upload is doing. */
  async requireOwned(id: string, ownerId: string): Promise<MediaAsset> {
    const asset = await this.findOwned(id, ownerId);
    if (!asset) {
      throw mediaError(404, 'media_not_found', 'Media not found');
    }
    return asset;
  }

  async findByIds(ids: string[]): Promise<Map<string, MediaAsset>> {
    if (ids.length === 0) {
      return new Map();
    }
    const found = await this.assets.findBy({ id: In(ids) });
    return new Map(found.map((asset) => [asset.id, asset]));
  }

  toResponse(asset: MediaAsset): MediaResponseDto {
    const ready = asset.status === 'ready';
    return {
      id: asset.id,
      kind: asset.kind === 'video' ? 'video' : 'photo',
      status: asset.status,
      url: ready ? this.storage.publicUrl(asset.storageKey) : null,
      posterUrl:
        ready && asset.posterKey !== null
          ? this.storage.publicUrl(asset.posterKey)
          : null,
      width: asset.width,
      height: asset.height,
      durationMs: asset.durationMs,
    };
  }
}

/** Objects are grouped by kind and by the month they were uploaded in. */
function storagePrefix(kind: MediaKind): string {
  const now = new Date();
  const month = String(now.getUTCMonth() + 1).padStart(2, '0');
  return `${kind}s/${now.getUTCFullYear()}/${month}`;
}

function required(file: Buffer | undefined): Buffer {
  if (!file || file.length === 0) {
    throw mediaError(400, 'photo_missing', 'Send the photo as "file"');
  }
  return file;
}
