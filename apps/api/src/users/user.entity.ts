import {
  Column,
  CreateDateColumn,
  Entity,
  PrimaryGeneratedColumn,
  UpdateDateColumn,
} from 'typeorm';

export const ACCOUNT_TYPES = ['individual', 'corporate'] as const;
export type AccountType = (typeof ACCOUNT_TYPES)[number];

export const USER_STATUSES = ['active', 'suspended'] as const;
export type UserStatus = (typeof USER_STATUSES)[number];

/** How the user's district was determined. */
export const DISTRICT_SOURCES = ['gps', 'manual'] as const;
export type DistrictSource = (typeof DISTRICT_SOURCES)[number];

@Entity({ name: 'users' })
export class User {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  /** E.164 format, e.g. +905321234567. Unique per account. */
  @Column({ type: 'varchar', length: 16, unique: true })
  phone: string;

  @Column({
    name: 'account_type',
    type: 'varchar',
    length: 16,
    default: 'individual',
  })
  accountType: AccountType;

  @Column({ type: 'varchar', length: 16, default: 'active' })
  status: UserStatus;

  /** Lower case, unique. Null until the user has set up their profile. */
  @Column({ type: 'varchar', length: 30, nullable: true, unique: true })
  username: string | null;

  /** Lower case, unique. Null until registration is completed. */
  @Column({ type: 'varchar', length: 254, nullable: true })
  email: string | null;

  /** Never set yet: e-mail verification comes with a mail provider. */
  @Column({ name: 'email_verified_at', type: 'timestamptz', nullable: true })
  emailVerifiedAt: Date | null;

  /** Null until the user has chosen a password. Never leaves the API. */
  @Column({
    name: 'password_hash',
    type: 'varchar',
    length: 255,
    nullable: true,
  })
  passwordHash: string | null;

  /** Wrong passwords in a row since the last successful sign-in. */
  @Column({ name: 'failed_logins', type: 'integer', default: 0 })
  failedLogins: number;

  /** Sign-in with a password is refused until then. */
  @Column({ name: 'locked_until', type: 'timestamptz', nullable: true })
  lockedUntil: Date | null;

  @Column({ name: 'display_name', type: 'varchar', length: 50, nullable: true })
  displayName: string | null;

  @Column({ type: 'varchar', length: 150, nullable: true })
  bio: string | null;

  /** The profile photo, a `media_assets` row of kind `avatar`. */
  @Column({ name: 'avatar_media_id', type: 'uuid', nullable: true })
  avatarMediaId: string | null;

  /**
   * The district the user was last seen in. Only the district is kept; the
   * coordinates it was resolved from are never stored.
   */
  @Column({ name: 'district_id', type: 'integer', nullable: true })
  districtId: number | null;

  @Column({
    name: 'district_source',
    type: 'varchar',
    length: 8,
    nullable: true,
  })
  districtSource: DistrictSource | null;

  @Column({ name: 'district_updated_at', type: 'timestamptz', nullable: true })
  districtUpdatedAt: Date | null;

  /** Number of posts the user has; kept in step by the posts module. */
  @Column({ name: 'post_count', type: 'integer', default: 0 })
  postCount: number;

  /** Number of accepted connections; kept in step by the network module. */
  @Column({ name: 'network_count', type: 'integer', default: 0 })
  networkCount: number;

  /**
   * Sum of the user's engagement events, cached. The engagement module
   * keeps it in step and can rebuild it from the events.
   */
  @Column({ name: 'engagement_score', type: 'integer', default: 0 })
  engagementScore: number;

  /** Whether connections may see when this user is online. */
  @Column({ name: 'show_presence', type: 'boolean', default: true })
  showPresence: boolean;

  @CreateDateColumn({ name: 'created_at', type: 'timestamptz' })
  createdAt: Date;

  @UpdateDateColumn({ name: 'updated_at', type: 'timestamptz' })
  updatedAt: Date;
}
