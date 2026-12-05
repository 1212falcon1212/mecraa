import { Column, Entity, PrimaryColumn, UpdateDateColumn } from 'typeorm';

export const PREFERENCE_KEYS = [
  'likes',
  'comments',
  'shares',
  'connections',
  'messages',
] as const;
export type PreferenceKey = (typeof PREFERENCE_KEYS)[number];

/**
 * Which kinds of push a user wants. It silences the phone only; the
 * notification centre lists everything regardless.
 */
@Entity({ name: 'notification_preferences' })
export class NotificationPreference {
  @PrimaryColumn({ name: 'user_id', type: 'uuid' })
  userId: string;

  @Column({ type: 'boolean', default: true })
  likes: boolean;

  @Column({ type: 'boolean', default: true })
  comments: boolean;

  @Column({ type: 'boolean', default: true })
  shares: boolean;

  /** Connection requests and their acceptance. */
  @Column({ type: 'boolean', default: true })
  connections: boolean;

  /** Messages and message requests. */
  @Column({ type: 'boolean', default: true })
  messages: boolean;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt: Date;
}
