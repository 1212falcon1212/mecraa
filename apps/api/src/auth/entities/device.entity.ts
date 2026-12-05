import {
  Column,
  CreateDateColumn,
  Entity,
  Index,
  PrimaryColumn,
} from 'typeorm';

export const DEVICE_PLATFORMS = ['ios', 'android'] as const;
export type DevicePlatform = (typeof DEVICE_PLATFORMS)[number];

/** One signed-in device: the session a refresh token belongs to. */
@Entity({ name: 'devices' })
export class Device {
  @PrimaryColumn('uuid')
  id: string;

  @Index('idx_devices_user')
  @Column({ name: 'user_id', type: 'uuid' })
  userId: string;

  /** SHA-256 of the current refresh secret; replaced on every refresh. */
  @Column({ name: 'refresh_token_hash', type: 'char', length: 64 })
  refreshTokenHash: string;

  @Column({ name: 'refresh_expires_at', type: 'timestamptz' })
  refreshExpiresAt: Date;

  @Column({ type: 'varchar', length: 16, nullable: true })
  platform: DevicePlatform | null;

  @Column({ type: 'varchar', length: 100, nullable: true })
  name: string | null;

  /** Where pushes for this session go; null until the app registers one. */
  @Column({ name: 'push_token', type: 'varchar', length: 4096, nullable: true })
  pushToken: string | null;

  @Column({ name: 'last_used_at', type: 'timestamptz' })
  lastUsedAt: Date;

  @Column({ name: 'revoked_at', type: 'timestamptz', nullable: true })
  revokedAt: Date | null;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}
