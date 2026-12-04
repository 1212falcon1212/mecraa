import {
  Column,
  CreateDateColumn,
  Entity,
  PrimaryColumn,
  PrimaryGeneratedColumn,
} from 'typeorm';

export const POST_TYPES = ['photo', 'video', 'text'] as const;
export type PostType = (typeof POST_TYPES)[number];

/** `network` posts are for the author's connections only. */
export const POST_VISIBILITIES = ['public', 'network'] as const;
export type PostVisibility = (typeof POST_VISIBILITIES)[number];

export const TEXT_POST_MAX_LENGTH = 280;
export const CAPTION_MAX_LENGTH = 2200;

@Entity({ name: 'posts' })
export class Post {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ name: 'author_id', type: 'uuid' })
  authorId: string;

  @Column({ type: 'varchar', length: 8 })
  type: PostType;

  /** The text of a text post, or the optional caption of a photo or video. */
  @Column({ type: 'varchar', length: CAPTION_MAX_LENGTH, nullable: true })
  body: string | null;

  /** The author's district when the post was created; set by the server. */
  @Column({ name: 'district_id', type: 'integer' })
  districtId: number;

  @Column({ name: 'place_id', type: 'uuid', nullable: true })
  placeId: string | null;

  @Column({ type: 'varchar', length: 8 })
  visibility: PostVisibility;

  @Column({ name: 'comments_enabled', type: 'boolean', default: true })
  commentsEnabled: boolean;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz', precision: 3 })
  createdAt: Date;
}

@Entity({ name: 'post_media' })
export class PostMedia {
  @PrimaryColumn({ name: 'post_id', type: 'uuid' })
  postId: string;

  @PrimaryColumn({ type: 'smallint' })
  position: number;

  @Column({ name: 'media_id', type: 'uuid', unique: true })
  mediaId: string;
}
