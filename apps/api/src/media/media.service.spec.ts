import { HttpException } from '@nestjs/common';
import sharp from 'sharp';
import type { Repository } from 'typeorm';
import type { MediaAsset } from './media-asset.entity.js';
import { MediaService } from './media.service.js';
import { InMemoryMediaStorage } from './storage/media-storage.js';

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
      url: `memory://media/${asset.storageKey}`,
      width: 64,
      height: 48,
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
