/**
 * Where media bytes are kept. Production talks to an S3-compatible service;
 * tests use the in-memory implementation below.
 */
export abstract class MediaStorage {
  abstract put(key: string, body: Buffer, contentType: string): Promise<void>;
  abstract get(key: string): Promise<Buffer>;
  abstract delete(key: string): Promise<void>;
  /** The address clients download `key` from. */
  abstract publicUrl(key: string): string;
}

/** Keeps objects in memory. For tests only. */
export class InMemoryMediaStorage extends MediaStorage {
  readonly objects = new Map<string, { body: Buffer; contentType: string }>();

  put(key: string, body: Buffer, contentType: string): Promise<void> {
    this.objects.set(key, { body, contentType });
    return Promise.resolve();
  }

  get(key: string): Promise<Buffer> {
    const found = this.objects.get(key);
    return found
      ? Promise.resolve(found.body)
      : Promise.reject(new Error(`No object at ${key}`));
  }

  delete(key: string): Promise<void> {
    this.objects.delete(key);
    return Promise.resolve();
  }

  publicUrl(key: string): string {
    return `memory://media/${key}`;
  }
}
