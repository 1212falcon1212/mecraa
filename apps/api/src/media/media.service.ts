import { randomUUID } from 'node:crypto';
import { Injectable, Logger } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { In, Repository } from 'typeorm';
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

@Injectable()
export class MediaService {
  private readonly logger = new Logger(MediaService.name);

  constructor(
    @InjectRepository(MediaAsset)
    private readonly assets: Repository<MediaAsset>,
    private readonly storage: MediaStorage,
  ) {}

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
  }

  private async store(
    ownerId: string,
    kind: MediaKind,
    photo: ProcessedPhoto,
  ): Promise<MediaAsset> {
    const now = new Date();
    const month = String(now.getUTCMonth() + 1).padStart(2, '0');
    const storageKey = `${kind}s/${now.getUTCFullYear()}/${month}/${randomUUID()}.jpg`;
    await this.storage.put(storageKey, photo.body, photo.mimeType);

    try {
      return await this.assets.save(
        this.assets.create({
          ownerId,
          kind,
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
   * The post photo, if it exists and belongs to `ownerId`. Profile photos are
   * not found here, so they cannot be attached to a post.
   */
  findOwned(id: string, ownerId: string): Promise<MediaAsset | null> {
    return this.assets.findOneBy({ id, ownerId, kind: 'photo' });
  }

  async findByIds(ids: string[]): Promise<Map<string, MediaAsset>> {
    if (ids.length === 0) {
      return new Map();
    }
    const found = await this.assets.findBy({ id: In(ids) });
    return new Map(found.map((asset) => [asset.id, asset]));
  }

  toResponse(asset: MediaAsset): MediaResponseDto {
    return {
      id: asset.id,
      url: this.storage.publicUrl(asset.storageKey),
      width: asset.width,
      height: asset.height,
    };
  }
}

function required(file: Buffer | undefined): Buffer {
  if (!file || file.length === 0) {
    throw mediaError(400, 'photo_missing', 'Send the photo as "file"');
  }
  return file;
}
