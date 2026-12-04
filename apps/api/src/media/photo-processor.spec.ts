import { HttpException } from '@nestjs/common';
import sharp from 'sharp';
import {
  AVATAR_HEIGHT,
  AVATAR_WIDTH,
  MAX_PHOTO_EDGE,
  processAvatar,
  processPhoto,
} from './photo-processor.js';

const solid = (width: number, height: number, channels: 3 | 4 = 3) =>
  sharp({
    create: {
      width,
      height,
      channels,
      background: { r: 20, g: 120, b: 140, alpha: 0 },
    },
  });

async function errorCode(promise: Promise<unknown>): Promise<unknown> {
  const error = await promise.catch((e: unknown) => e);
  expect(error).toBeInstanceOf(HttpException);
  return ((error as HttpException).getResponse() as { code: string }).code;
}

describe('processPhoto', () => {
  it('removes EXIF, including GPS coordinates', async () => {
    const input = await solid(400, 300)
      .withExif({
        IFD0: { Make: 'Phone' },
        IFD3: {
          GPSLatitudeRef: 'N',
          GPSLatitude: '40/1 59/1 0/1',
          GPSLongitudeRef: 'E',
          GPSLongitude: '29/1 1/1 0/1',
        },
      })
      .jpeg()
      .toBuffer();
    expect((await sharp(input).metadata()).exif).toBeDefined();

    const photo = await processPhoto(input);

    const metadata = await sharp(photo.body).metadata();
    expect(metadata.exif).toBeUndefined();
    expect(metadata.xmp).toBeUndefined();
    expect(metadata.format).toBe('jpeg');
    expect(photo).toMatchObject({
      mimeType: 'image/jpeg',
      width: 400,
      height: 300,
    });
  });

  it('applies the EXIF orientation before dropping it', async () => {
    const input = await solid(400, 200)
      .withMetadata({ orientation: 6 })
      .jpeg()
      .toBuffer();

    const photo = await processPhoto(input);

    expect([photo.width, photo.height]).toEqual([200, 400]);
  });

  it('shrinks large photos to the longest allowed edge', async () => {
    const input = await solid(4096, 1024).jpeg().toBuffer();

    const photo = await processPhoto(input);

    expect(photo.width).toBe(MAX_PHOTO_EDGE);
    expect(photo.height).toBe(512);
  });

  it('does not enlarge small photos', async () => {
    const photo = await processPhoto(await solid(120, 80).webp().toBuffer());

    expect([photo.width, photo.height]).toEqual([120, 80]);
  });

  it('turns PNG and WebP into JPEG', async () => {
    const photo = await processPhoto(await solid(50, 50, 4).png().toBuffer());

    expect((await sharp(photo.body).metadata()).format).toBe('jpeg');
  });

  it('rejects formats outside JPEG, PNG and WebP', async () => {
    const gif = await solid(10, 10).gif().toBuffer();

    expect(await errorCode(processPhoto(gif))).toBe('photo_unsupported');
  });

  it('rejects files that are not images, whatever they claim to be', async () => {
    const fake = Buffer.from('<html>not a photo</html>');

    expect(await errorCode(processPhoto(fake))).toBe('photo_unsupported');
  });
});

describe('processAvatar', () => {
  const solid = (width: number, height: number) =>
    sharp({ create: { width, height, channels: 3, background: '#2a7f8f' } })
      .jpeg()
      .toBuffer();

  it('crops wide, tall and small photos to the avatar card', async () => {
    for (const [width, height] of [
      [1600, 900],
      [600, 2400],
      [90, 60],
    ]) {
      const avatar = await processAvatar(await solid(width, height));

      expect([avatar.width, avatar.height]).toEqual([
        AVATAR_WIDTH,
        AVATAR_HEIGHT,
      ]);
      expect(avatar.mimeType).toBe('image/jpeg');
    }
  });

  it('keeps the centre of the photo', async () => {
    // Red on the left third, blue in the middle, red on the right.
    const red = await sharp({
      create: { width: 300, height: 300, channels: 3, background: '#ff0000' },
    })
      .png()
      .toBuffer();
    const striped = await sharp({
      create: { width: 900, height: 300, channels: 3, background: '#0000ff' },
    })
      .composite([
        { input: red, left: 0, top: 0 },
        { input: red, left: 600, top: 0 },
      ])
      .png()
      .toBuffer();

    const avatar = await processAvatar(striped);
    const { data } = await sharp(avatar.body)
      .raw()
      .toBuffer({ resolveWithObject: true });

    // The top-left pixel comes from the blue middle band.
    expect(data[0]).toBeLessThan(40);
    expect(data[2]).toBeGreaterThan(200);
  });

  it('removes EXIF and rejects files that are not photos', async () => {
    const withGps = await sharp({
      create: { width: 400, height: 600, channels: 3, background: '#2a7f8f' },
    })
      .withExif({ IFD3: { GPSLatitudeRef: 'N', GPSLatitude: '40/1 59/1 0/1' } })
      .jpeg()
      .toBuffer();

    const avatar = await processAvatar(withGps);

    expect((await sharp(avatar.body).metadata()).exif).toBeUndefined();
    await expect(processAvatar(Buffer.from('not a photo'))).rejects.toThrow();
  });
});
