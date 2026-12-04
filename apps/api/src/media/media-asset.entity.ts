import {
  Column,
  CreateDateColumn,
  Entity,
  PrimaryGeneratedColumn,
} from 'typeorm';

export const MEDIA_KINDS = ['photo', 'avatar', 'video'] as const;
export type MediaKind = (typeof MEDIA_KINDS)[number];

export const MEDIA_STATUSES = ['processing', 'ready', 'failed'] as const;
export type MediaStatus = (typeof MEDIA_STATUSES)[number];

/** A file kept in object storage. The bytes live there; this row describes them. */
@Entity({ name: 'media_assets' })
export class MediaAsset {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ name: 'owner_id', type: 'uuid' })
  ownerId: string;

  @Column({ type: 'varchar', length: 16 })
  kind: MediaKind;

  /** Object key inside the media bucket. Random, so it cannot be guessed. */
  @Column({ name: 'storage_key', type: 'varchar', length: 120, unique: true })
  storageKey: string;

  /** Photos are ready at once; videos after they have been transcoded. */
  @Column({ type: 'varchar', length: 12, default: 'ready' })
  status: MediaStatus;

  /** A video's poster image, next to it in the bucket. */
  @Column({ name: 'poster_key', type: 'varchar', length: 120, nullable: true })
  posterKey: string | null;

  @Column({ name: 'duration_ms', type: 'integer', nullable: true })
  durationMs: number | null;

  @Column({ name: 'mime_type', type: 'varchar', length: 40 })
  mimeType: string;

  /** Zero while a video is being processed, like height and byteSize. */
  @Column({ type: 'integer' })
  width: number;

  @Column({ type: 'integer' })
  height: number;

  @Column({ name: 'byte_size', type: 'integer' })
  byteSize: number;

  /** When a message took the asset; such an asset cannot be posted. */
  @Column({ name: 'claimed_at', type: 'timestamptz', nullable: true })
  claimedAt: Date | null;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}
