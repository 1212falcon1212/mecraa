import {
  Column,
  CreateDateColumn,
  Entity,
  PrimaryColumn,
  PrimaryGeneratedColumn,
} from 'typeorm';

export const STORY_TYPES = ['photo', 'video'] as const;
export type StoryType = (typeof STORY_TYPES)[number];

/** `network` stories are for the author's connections only. */
export const STORY_VISIBILITIES = ['public', 'network'] as const;
export type StoryVisibility = (typeof STORY_VISIBILITIES)[number];

export const STORY_CAPTION_MAX_LENGTH = 280;

/** How long a story is shown after it was shared. */
export const STORY_LIFETIME_MS = 24 * 60 * 60 * 1000;

@Entity({ name: 'stories' })
export class Story {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ name: 'author_id', type: 'uuid' })
  authorId: string;

  @Column({ type: 'varchar', length: 8 })
  type: StoryType;

  @Column({ name: 'media_id', type: 'uuid', unique: true })
  mediaId: string;

  @Column({ type: 'varchar', length: STORY_CAPTION_MAX_LENGTH, nullable: true })
  caption: string | null;

  /** The author's district when the story was shared; set by the server. */
  @Column({ name: 'district_id', type: 'integer' })
  districtId: number;

  @Column({ name: 'place_id', type: 'uuid', nullable: true })
  placeId: string | null;

  @Column({ type: 'varchar', length: 8 })
  visibility: StoryVisibility;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz', precision: 3 })
  createdAt: Date;

  /** From this moment on the story is no longer shown to anyone. */
  @Column({ name: 'expires_at', type: 'timestamptz', precision: 3 })
  expiresAt: Date;
}

@Entity({ name: 'story_views' })
export class StoryView {
  @PrimaryColumn({ name: 'story_id', type: 'uuid' })
  storyId: string;

  @PrimaryColumn({ name: 'viewer_id', type: 'uuid' })
  viewerId: string;

  @CreateDateColumn({ name: 'viewed_at', type: 'timestamptz', precision: 3 })
  viewedAt: Date;
}

/** How many stories an archive holds; the oldest makes room for the next. */
export const STORY_ARCHIVE_LIMIT = 10;

@Entity({ name: 'story_archive' })
export class StoryArchive {
  @PrimaryColumn({ name: 'story_id', type: 'uuid' })
  storyId: string;

  @Column({ name: 'user_id', type: 'uuid' })
  userId: string;

  @CreateDateColumn({ name: 'archived_at', type: 'timestamptz', precision: 3 })
  archivedAt: Date;
}
