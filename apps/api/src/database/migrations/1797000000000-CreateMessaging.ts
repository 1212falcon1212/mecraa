import type { MigrationInterface, QueryRunner } from 'typeorm';

export class CreateMessaging1797000000000 implements MigrationInterface {
  name = 'CreateMessaging1797000000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE conversations (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        user_low_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        user_high_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        created_at timestamptz NOT NULL DEFAULT now(),
        last_message_at timestamptz(3),
        CONSTRAINT uq_conversations_pair UNIQUE (user_low_id, user_high_id),
        CONSTRAINT chk_conversations_order CHECK (user_low_id < user_high_id)
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_conversations_high ON conversations (user_high_id)',
    );
    await queryRunner.query(`
      CREATE TABLE conversation_members (
        conversation_id uuid NOT NULL
          REFERENCES conversations (id) ON DELETE CASCADE,
        user_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        state varchar(16) NOT NULL DEFAULT 'active',
        unread_count integer NOT NULL DEFAULT 0,
        last_read_at timestamptz(3),
        cleared_at timestamptz(3),
        PRIMARY KEY (conversation_id, user_id),
        CONSTRAINT chk_conversation_members_state
          CHECK (state IN ('active', 'request')),
        CONSTRAINT chk_conversation_members_unread CHECK (unread_count >= 0)
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_conversation_members_user ON conversation_members (user_id, state)',
    );
    await queryRunner.query(`
      CREATE TABLE messages (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        conversation_id uuid NOT NULL
          REFERENCES conversations (id) ON DELETE CASCADE,
        sender_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        type varchar(16) NOT NULL,
        body varchar(2000),
        post_id uuid REFERENCES posts (id) ON DELETE SET NULL,
        -- Millisecond precision, so that a cursor built from a JavaScript
        -- date compares exactly.
        created_at timestamptz(3) NOT NULL DEFAULT now(),
        CONSTRAINT chk_messages_type CHECK (type IN ('text', 'post')),
        CONSTRAINT chk_messages_text
          CHECK (type <> 'text' OR char_length(body) > 0)
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_messages_conversation ON messages (conversation_id, created_at DESC, id DESC)',
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query('DROP TABLE messages');
    await queryRunner.query('DROP TABLE conversation_members');
    await queryRunner.query('DROP TABLE conversations');
  }
}
