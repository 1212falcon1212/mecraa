import {
  Column,
  CreateDateColumn,
  Entity,
  PrimaryGeneratedColumn,
} from 'typeorm';

export const MEDIA_KINDS = ['photo', 'avatar'] as const;
export type MediaKind = (typeof MEDIA_KINDS)[number];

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

  @Column({ name: 'mime_type', type: 'varchar', length: 40 })
  mimeType: string;

  @Column({ type: 'integer' })
  width: number;

  @Column({ type: 'integer' })
  height: number;

  @Column({ name: 'byte_size', type: 'integer' })
  byteSize: number;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}
