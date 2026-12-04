import type { MigrationInterface, QueryRunner } from 'typeorm';

export class AddVideoNetworkEngagement1796800000000 implements MigrationInterface {
  name = 'AddVideoNetworkEngagement1796800000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    // Videos are stored before they are transcoded; their size is known
    // only once they are ready.
    await queryRunner.query(`
      ALTER TABLE media_assets
        ADD COLUMN status varchar(12) NOT NULL DEFAULT 'ready',
        ADD COLUMN duration_ms integer,
        ADD COLUMN poster_key varchar(120),
        DROP CONSTRAINT chk_media_assets_kind,
        DROP CONSTRAINT chk_media_assets_size,
        ADD CONSTRAINT chk_media_assets_kind
          CHECK (kind IN ('photo', 'avatar', 'video')),
        ADD CONSTRAINT chk_media_assets_status
          CHECK (status IN ('processing', 'ready', 'failed')),
        ADD CONSTRAINT chk_media_assets_size
          CHECK (status <> 'ready'
            OR (width > 0 AND height > 0 AND byte_size > 0))
    `);
    await queryRunner.query(`
      ALTER TABLE posts
        DROP CONSTRAINT chk_posts_type,
        ADD CONSTRAINT chk_posts_type
          CHECK (type IN ('photo', 'video', 'text'))
    `);
    await queryRunner.query(
      `CREATE INDEX idx_posts_district_feed
         ON posts (district_id, created_at DESC, id DESC)
         WHERE visibility = 'public'`,
    );

    // One row per pair of users, whoever asked first.
    await queryRunner.query(`
      CREATE TABLE connections (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        requester_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        addressee_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        status varchar(8) NOT NULL DEFAULT 'pending',
        created_at timestamptz NOT NULL DEFAULT now(),
        responded_at timestamptz,
        CONSTRAINT chk_connections_status
          CHECK (status IN ('pending', 'accepted')),
        CONSTRAINT chk_connections_not_self
          CHECK (requester_id <> addressee_id)
      )
    `);
    await queryRunner.query(`
      CREATE UNIQUE INDEX uq_connections_pair ON connections (
        LEAST(requester_id, addressee_id),
        GREATEST(requester_id, addressee_id)
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_connections_addressee ON connections (addressee_id, status)',
    );
    await queryRunner.query(
      'CREATE INDEX idx_connections_requester ON connections (requester_id, status)',
    );

    await queryRunner.query(`
      CREATE TABLE likes (
        post_id uuid NOT NULL REFERENCES posts (id) ON DELETE CASCADE,
        user_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        created_at timestamptz NOT NULL DEFAULT now(),
        PRIMARY KEY (post_id, user_id)
      )
    `);
    await queryRunner.query(`
      CREATE TABLE comments (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        post_id uuid NOT NULL REFERENCES posts (id) ON DELETE CASCADE,
        author_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        body varchar(500) NOT NULL,
        created_at timestamptz(3) NOT NULL DEFAULT now()
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_comments_post ON comments (post_id, created_at, id)',
    );
    await queryRunner.query(`
      CREATE TABLE shares (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        post_id uuid NOT NULL REFERENCES posts (id) ON DELETE CASCADE,
        sender_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        recipient_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        created_at timestamptz NOT NULL DEFAULT now(),
        CONSTRAINT uq_shares_once UNIQUE (post_id, sender_id, recipient_id)
      )
    `);

    // The log every score is derived from. points is what the event did to
    // the recipient's score: positive when earned, negative when taken
    // back, zero when the interaction does not count.
    await queryRunner.query(`
      CREATE TABLE engagement_events (
        id bigserial PRIMARY KEY,
        recipient_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        actor_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        post_id uuid NOT NULL REFERENCES posts (id) ON DELETE CASCADE,
        kind varchar(8) NOT NULL,
        undo boolean NOT NULL DEFAULT false,
        points integer NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now(),
        CONSTRAINT chk_engagement_events_kind
          CHECK (kind IN ('like', 'comment', 'share'))
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_engagement_events_recipient ON engagement_events (recipient_id)',
    );
    await queryRunner.query(
      'CREATE INDEX idx_engagement_events_actor_post ON engagement_events (post_id, actor_id, kind)',
    );

    // Cached values; engagement_score can be rebuilt from the events.
    await queryRunner.query(`
      ALTER TABLE users
        ADD COLUMN network_count integer NOT NULL DEFAULT 0,
        ADD COLUMN engagement_score integer NOT NULL DEFAULT 0,
        ADD CONSTRAINT chk_users_network_count CHECK (network_count >= 0)
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      'ALTER TABLE users DROP COLUMN network_count, DROP COLUMN engagement_score',
    );
    await queryRunner.query('DROP TABLE engagement_events');
    await queryRunner.query('DROP TABLE shares');
    await queryRunner.query('DROP TABLE comments');
    await queryRunner.query('DROP TABLE likes');
    await queryRunner.query('DROP TABLE connections');
    await queryRunner.query('DROP INDEX idx_posts_district_feed');
    await queryRunner.query(`DELETE FROM posts WHERE type = 'video'`);
    await queryRunner.query(`
      ALTER TABLE posts
        DROP CONSTRAINT chk_posts_type,
        ADD CONSTRAINT chk_posts_type CHECK (type IN ('photo', 'text'))
    `);
    await queryRunner.query(`DELETE FROM media_assets WHERE kind = 'video'`);
    await queryRunner.query(`
      ALTER TABLE media_assets
        DROP CONSTRAINT chk_media_assets_kind,
        DROP CONSTRAINT chk_media_assets_size,
        DROP CONSTRAINT chk_media_assets_status,
        DROP COLUMN status,
        DROP COLUMN duration_ms,
        DROP COLUMN poster_key,
        ADD CONSTRAINT chk_media_assets_kind
          CHECK (kind IN ('photo', 'avatar')),
        ADD CONSTRAINT chk_media_assets_size
          CHECK (width > 0 AND height > 0 AND byte_size > 0)
    `);
  }
}
