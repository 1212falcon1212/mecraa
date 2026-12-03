import type { MigrationInterface, QueryRunner } from 'typeorm';

export class CreatePosts1796600000000 implements MigrationInterface {
  name = 'CreatePosts1796600000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE media_assets (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        kind varchar(16) NOT NULL,
        storage_key varchar(120) NOT NULL,
        mime_type varchar(40) NOT NULL,
        width integer NOT NULL,
        height integer NOT NULL,
        byte_size integer NOT NULL,
        created_at timestamptz NOT NULL DEFAULT now(),
        CONSTRAINT uq_media_assets_storage_key UNIQUE (storage_key),
        CONSTRAINT chk_media_assets_kind CHECK (kind IN ('photo')),
        CONSTRAINT chk_media_assets_size
          CHECK (width > 0 AND height > 0 AND byte_size > 0)
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_media_assets_owner ON media_assets (owner_id)',
    );

    // A place is a name inside a district. No coordinates are kept.
    // name_key is the name lower-cased (Turkish rules) with single spaces,
    // so "Moda  Sahil" and "moda sahil" are the same place.
    await queryRunner.query(`
      CREATE TABLE places (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        district_id integer NOT NULL REFERENCES districts (id),
        name varchar(80) NOT NULL,
        name_key varchar(80) NOT NULL,
        created_by uuid REFERENCES users (id) ON DELETE SET NULL,
        created_at timestamptz NOT NULL DEFAULT now(),
        CONSTRAINT uq_places_district_name UNIQUE (district_id, name_key)
      )
    `);

    // created_at has millisecond precision so that it survives the round
    // trip through a pagination cursor unchanged.
    await queryRunner.query(`
      CREATE TABLE posts (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        author_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        type varchar(8) NOT NULL,
        body varchar(2200),
        district_id integer NOT NULL REFERENCES districts (id),
        place_id uuid REFERENCES places (id),
        visibility varchar(8) NOT NULL,
        comments_enabled boolean NOT NULL DEFAULT true,
        created_at timestamptz(3) NOT NULL DEFAULT now(),
        CONSTRAINT chk_posts_type CHECK (type IN ('photo', 'text')),
        CONSTRAINT chk_posts_visibility
          CHECK (visibility IN ('public', 'network')),
        CONSTRAINT chk_posts_text_body
          CHECK (type <> 'text' OR (body IS NOT NULL AND char_length(body) <= 280))
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_posts_author ON posts (author_id, created_at DESC, id DESC)',
    );

    // A media asset belongs to at most one post.
    await queryRunner.query(`
      CREATE TABLE post_media (
        post_id uuid NOT NULL REFERENCES posts (id) ON DELETE CASCADE,
        position smallint NOT NULL,
        media_id uuid NOT NULL REFERENCES media_assets (id),
        PRIMARY KEY (post_id, position),
        CONSTRAINT uq_post_media_media UNIQUE (media_id)
      )
    `);

    await queryRunner.query(`
      ALTER TABLE users
        ADD COLUMN post_count integer NOT NULL DEFAULT 0,
        ADD CONSTRAINT chk_users_post_count CHECK (post_count >= 0)
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query('ALTER TABLE users DROP COLUMN post_count');
    await queryRunner.query('DROP TABLE post_media');
    await queryRunner.query('DROP TABLE posts');
    await queryRunner.query('DROP TABLE places');
    await queryRunner.query('DROP TABLE media_assets');
  }
}
