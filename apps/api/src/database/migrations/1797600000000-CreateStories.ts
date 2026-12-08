import type { MigrationInterface, QueryRunner } from 'typeorm';

export class CreateStories1797600000000 implements MigrationInterface {
  name = 'CreateStories1797600000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE stories (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        author_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        type varchar(8) NOT NULL,
        media_id uuid NOT NULL REFERENCES media_assets (id) ON DELETE CASCADE,
        caption varchar(280),
        district_id integer NOT NULL REFERENCES districts (id),
        place_id uuid REFERENCES places (id),
        visibility varchar(8) NOT NULL,
        created_at timestamptz(3) NOT NULL DEFAULT now(),
        expires_at timestamptz(3) NOT NULL,
        CONSTRAINT uq_stories_media UNIQUE (media_id),
        CONSTRAINT chk_stories_type CHECK (type IN ('photo', 'video')),
        CONSTRAINT chk_stories_visibility
          CHECK (visibility IN ('public', 'network'))
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_stories_author ON stories (author_id, expires_at)',
    );
    await queryRunner.query(
      'CREATE INDEX idx_stories_district ON stories (district_id, expires_at)',
    );

    // One row per viewer, however often they watch.
    await queryRunner.query(`
      CREATE TABLE story_views (
        story_id uuid NOT NULL REFERENCES stories (id) ON DELETE CASCADE,
        viewer_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        viewed_at timestamptz(3) NOT NULL DEFAULT now(),
        PRIMARY KEY (story_id, viewer_id)
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_story_views_viewer ON story_views (viewer_id)',
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query('DROP TABLE story_views');
    await queryRunner.query('DROP TABLE stories');
  }
}
