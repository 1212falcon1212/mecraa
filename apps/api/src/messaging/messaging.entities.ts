import {
  Column,
  CreateDateColumn,
  Entity,
  PrimaryColumn,
  PrimaryGeneratedColumn,
} from 'typeorm';

/**
 * The one thread between two users. The pair is stored in id order so that
 * it can exist only once.
 */
@Entity({ name: 'conversations' })
export class Conversation {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ name: 'user_low_id', type: 'uuid' })
  userLowId: string;

  @Column({ name: 'user_high_id', type: 'uuid' })
  userHighId: string;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;

  /** Null until the first message. */
  @Column({
    name: 'last_message_at',
    type: 'timestamptz',
    precision: 3,
    nullable: true,
  })
  lastMessageAt: Date | null;
}

/**
 * `active`: the thread is in the member's inbox. `request`: it waits in
 * their request box, because the other side wrote without being connected
 * to them and they have not accepted yet.
 */
export type MemberState = 'active' | 'request';

/** One side's own view of a conversation. */
@Entity({ name: 'conversation_members' })
export class ConversationMember {
  @PrimaryColumn({ name: 'conversation_id', type: 'uuid' })
  conversationId: string;

  @PrimaryColumn({ name: 'user_id', type: 'uuid' })
  userId: string;

  @Column({ type: 'varchar', length: 16, default: 'active' })
  state: MemberState;

  @Column({ name: 'unread_count', type: 'integer', default: 0 })
  unreadCount: number;

  @Column({
    name: 'last_read_at',
    type: 'timestamptz',
    precision: 3,
    nullable: true,
  })
  lastReadAt: Date | null;

  /**
   * Set when the member deletes the conversation: they no longer see
   * anything sent up to this moment. The other side keeps everything.
   */
  @Column({
    name: 'cleared_at',
    type: 'timestamptz',
    precision: 3,
    nullable: true,
  })
  clearedAt: Date | null;
}

export type MessageType = 'text' | 'post' | 'photo' | 'video' | 'story';

/** What a story reply carries when the reader only tapped the heart. */
export const STORY_HEART = '❤️';

@Entity({ name: 'messages' })
export class Message {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ name: 'conversation_id', type: 'uuid' })
  conversationId: string;

  @Column({ name: 'sender_id', type: 'uuid' })
  senderId: string;

  @Column({ type: 'varchar', length: 16 })
  type: MessageType;

  @Column({ type: 'varchar', length: 2000, nullable: true })
  body: string | null;

  /** The shared post of a `post` message; null once that post is deleted. */
  @Column({ name: 'post_id', type: 'uuid', nullable: true })
  postId: string | null;

  /**
   * The story a `story` message answers; null once that story is deleted.
   * The answer itself, a text or a heart, is in [body].
   */
  @Column({ name: 'story_id', type: 'uuid', nullable: true })
  storyId: string | null;

  /**
   * The photo or video of a media message; null once a view-once one has
   * been opened and its file removed.
   */
  @Column({ name: 'media_id', type: 'uuid', nullable: true })
  mediaId: string | null;

  /** The recipient may open the media once; it is never listed. */
  @Column({ name: 'view_once', type: 'boolean', default: false })
  viewOnce: boolean;

  @Column({
    name: 'opened_at',
    type: 'timestamptz',
    precision: 3,
    nullable: true,
  })
  openedAt: Date | null;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz', precision: 3 })
  createdAt: Date;
}
