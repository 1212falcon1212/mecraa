import type { MigrationInterface, QueryRunner } from 'typeorm';

export class AddPushAndPreferences1797400000000 implements MigrationInterface {
  name = 'AddPushAndPreferences1797400000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    // Where pushes for this session go. A token names one installation of
    // the app, so it belongs to one session at a time.
    await queryRunner.query(
      'ALTER TABLE devices ADD COLUMN push_token varchar(4096)',
    );
    await queryRunner.query(
      'CREATE UNIQUE INDEX uq_devices_push_token ON devices (push_token)',
    );
    // A missing row means everything is on.
    await queryRunner.query(`
      CREATE TABLE notification_preferences (
        user_id uuid PRIMARY KEY REFERENCES users (id) ON DELETE CASCADE,
        likes boolean NOT NULL DEFAULT true,
        comments boolean NOT NULL DEFAULT true,
        shares boolean NOT NULL DEFAULT true,
        connections boolean NOT NULL DEFAULT true,
        messages boolean NOT NULL DEFAULT true,
        updated_at timestamptz NOT NULL DEFAULT now()
      )
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query('DROP TABLE notification_preferences');
    await queryRunner.query('DROP INDEX uq_devices_push_token');
    await queryRunner.query('ALTER TABLE devices DROP COLUMN push_token');
  }
}
