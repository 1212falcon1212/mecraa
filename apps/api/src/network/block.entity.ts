import { CreateDateColumn, Entity, PrimaryColumn } from 'typeorm';

/**
 * `blockerId` wants nothing to do with `blockedId`. While the row exists
 * the two do not see each other's profile, posts or comments and cannot
 * connect, in either direction. Only the blocker can lift it.
 */
@Entity({ name: 'blocks' })
export class Block {
  @PrimaryColumn({ name: 'blocker_id', type: 'uuid' })
  blockerId: string;

  @PrimaryColumn({ name: 'blocked_id', type: 'uuid' })
  blockedId: string;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;
}
