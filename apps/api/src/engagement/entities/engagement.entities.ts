import {
  Column,
  CreateDateColumn,
  Entity,
  PrimaryColumn,
  PrimaryGeneratedColumn,
} from 'typeorm';

export const COMMENT_MAX_LENGTH = 500;

@Entity({ name: 'likes' })
export class Like {
  @PrimaryColumn({ name: 'post_id', type: 'uuid' })
  postId: string;

  @PrimaryColumn({ name: 'user_id', type: 'uuid' })
  userId: string;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

@Entity({ name: 'comments' })
export class Comment {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ name: 'post_id', type: 'uuid' })
  postId: string;

  @Column({ name: 'author_id', type: 'uuid' })
  authorId: string;

  @Column({ type: 'varchar', length: COMMENT_MAX_LENGTH })
  body: string;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz', precision: 3 })
  createdAt: Date;
}

/** A post sent to one connection. */
@Entity({ name: 'shares' })
export class Share {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ name: 'post_id', type: 'uuid' })
  postId: string;

  @Column({ name: 'sender_id', type: 'uuid' })
  senderId: string;

  @Column({ name: 'recipient_id', type: 'uuid' })
  recipientId: string;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}

export const ENGAGEMENT_KINDS = ['like', 'comment', 'share'] as const;
export type EngagementKind = (typeof ENGAGEMENT_KINDS)[number];

/**
 * One interaction with a post, or its undoing. A user's engagement score is
 * the sum of `points` over the events they are the recipient of.
 */
@Entity({ name: 'engagement_events' })
export class EngagementEvent {
  @PrimaryGeneratedColumn('increment', { type: 'bigint' })
  id: string;

  /** The post's author, whose score the event changes. */
  @Column({ name: 'recipient_id', type: 'uuid' })
  recipientId: string;

  @Column({ name: 'actor_id', type: 'uuid' })
  actorId: string;

  @Column({ name: 'post_id', type: 'uuid' })
  postId: string;

  @Column({ type: 'varchar', length: 8 })
  kind: EngagementKind;

  /** True when the event takes an interaction back. */
  @Column({ type: 'boolean', default: false })
  undo: boolean;

  @Column({ type: 'integer' })
  points: number;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}
