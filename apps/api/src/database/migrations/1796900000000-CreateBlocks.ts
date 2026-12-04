import type { MigrationInterface, QueryRunner } from 'typeorm';

export class CreateBlocks1796900000000 implements MigrationInterface {
  name = 'CreateBlocks1796900000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE blocks (
        blocker_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        blocked_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        created_at timestamptz NOT NULL DEFAULT now(),
        PRIMARY KEY (blocker_id, blocked_id),
        CONSTRAINT chk_blocks_not_self CHECK (blocker_id <> blocked_id)
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_blocks_blocked ON blocks (blocked_id)',
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query('DROP TABLE blocks');
  }
}
