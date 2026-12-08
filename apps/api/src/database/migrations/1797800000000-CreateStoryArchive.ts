import type { MigrationInterface, QueryRunner } from 'typeorm';

export class CreateStoryArchive1797800000000 implements MigrationInterface {
  name = 'CreateStoryArchive1797800000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    // The stories their author chose to keep past the 24 hours. Only the
    // author ever sees them.
    await queryRunner.query(`
      CREATE TABLE story_archive (
        story_id uuid PRIMARY KEY REFERENCES stories (id) ON DELETE CASCADE,
        user_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        archived_at timestamptz(3) NOT NULL DEFAULT now()
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_story_archive_user ON story_archive (user_id, archived_at DESC)',
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query('DROP TABLE story_archive');
  }
}
