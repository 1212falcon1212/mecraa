import { randomUUID } from 'node:crypto';
import { Injectable, Logger } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { In, Repository } from 'typeorm';
import type { MediaResponseDto } from './dto/media-response.dto.js';
import { MediaAsset } from './media-asset.entity.js';
import { mediaError } from './media.errors.js';
import { processPhoto } from './photo-processor.js';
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
    if (!file || file.length === 0) {
      throw mediaError(400, 'photo_missing', 'Send the photo as "file"');
    }
    const photo = await processPhoto(file);

    const now = new Date();
    const month = String(now.getUTCMonth() + 1).padStart(2, '0');
    const storageKey = `photos/${now.getUTCFullYear()}/${month}/${randomUUID()}.jpg`;
    await this.storage.put(storageKey, photo.body, photo.mimeType);

    try {
      return await this.assets.save(
        this.assets.create({
          ownerId,
          kind: 'photo',
          storageKey,
          mimeType: photo.mimeType,
          width: photo.width,
          height: photo.height,
          byteSize: photo.body.length,
        }),
      );
    } catch (error) {
      // Do not leave an object behind that no row points to.
      await this.storage.delete(storageKey).catch((cause: unknown) => {
        this.logger.warn(`Could not remove ${storageKey}: ${String(cause)}`);
      });
      throw error;
    }
  }

  /** The asset, if it exists and belongs to `ownerId`. */
  findOwned(id: string, ownerId: string): Promise<MediaAsset | null> {
    return this.assets.findOneBy({ id, ownerId });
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
