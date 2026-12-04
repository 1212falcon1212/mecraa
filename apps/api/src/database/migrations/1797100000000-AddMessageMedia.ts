import type { MigrationInterface, QueryRunner } from 'typeorm';

export class AddMessageMedia1797100000000 implements MigrationInterface {
  name = 'AddMessageMedia1797100000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    // Set when a message takes the asset, so that it cannot also be posted
    // or sent a second time.
    await queryRunner.query(
      'ALTER TABLE media_assets ADD COLUMN claimed_at timestamptz',
    );
    await queryRunner.query(`
      ALTER TABLE messages
        ADD COLUMN media_id uuid UNIQUE
          REFERENCES media_assets (id) ON DELETE SET NULL,
        ADD COLUMN view_once boolean NOT NULL DEFAULT false,
        ADD COLUMN opened_at timestamptz(3),
        DROP CONSTRAINT chk_messages_type,
        ADD CONSTRAINT chk_messages_type
          CHECK (type IN ('text', 'post', 'photo', 'video')),
        ADD CONSTRAINT chk_messages_view_once
          CHECK (NOT view_once OR type IN ('photo', 'video'))
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      "DELETE FROM messages WHERE type IN ('photo', 'video')",
    );
    await queryRunner.query(`
      ALTER TABLE messages
        DROP CONSTRAINT chk_messages_view_once,
        DROP CONSTRAINT chk_messages_type,
        ADD CONSTRAINT chk_messages_type CHECK (type IN ('text', 'post')),
        DROP COLUMN opened_at,
        DROP COLUMN view_once,
        DROP COLUMN media_id
    `);
    await queryRunner.query('ALTER TABLE media_assets DROP COLUMN claimed_at');
  }
}
