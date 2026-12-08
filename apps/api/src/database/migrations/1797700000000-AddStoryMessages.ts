import type { MigrationInterface, QueryRunner } from 'typeorm';

export class AddStoryMessages1797700000000 implements MigrationInterface {
  name = 'AddStoryMessages1797700000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    // A reply to a story is a message that points at it. The message stays
    // when the story is deleted; it then says the story is gone.
    await queryRunner.query(`
      ALTER TABLE messages
        ADD COLUMN story_id uuid REFERENCES stories (id) ON DELETE SET NULL,
        DROP CONSTRAINT chk_messages_type,
        ADD CONSTRAINT chk_messages_type
          CHECK (type IN ('text', 'post', 'photo', 'video', 'story')),
        ADD CONSTRAINT chk_messages_story
          CHECK (type <> 'story' OR char_length(body) > 0)
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query("DELETE FROM messages WHERE type = 'story'");
    await queryRunner.query(`
      ALTER TABLE messages
        DROP CONSTRAINT chk_messages_story,
        DROP CONSTRAINT chk_messages_type,
        ADD CONSTRAINT chk_messages_type
          CHECK (type IN ('text', 'post', 'photo', 'video')),
        DROP COLUMN story_id
    `);
  }
}
