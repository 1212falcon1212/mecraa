import type { MigrationInterface, QueryRunner } from 'typeorm';

export class AddUserProfile1796500000000 implements MigrationInterface {
  name = 'AddUserProfile1796500000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    // Usernames are stored lower-case (enforced by the check), so a plain
    // unique constraint makes them unique regardless of the case typed.
    await queryRunner.query(`
      ALTER TABLE users
        ADD COLUMN username varchar(30),
        ADD COLUMN display_name varchar(50),
        ADD COLUMN bio varchar(150),
        ADD CONSTRAINT uq_users_username UNIQUE (username),
        ADD CONSTRAINT chk_users_username
          CHECK (username IS NULL OR username ~ '^[a-z0-9._]{3,30}$')
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      ALTER TABLE users
        DROP COLUMN bio,
        DROP COLUMN display_name,
        DROP COLUMN username
    `);
  }
}
