import type { MigrationInterface, QueryRunner } from 'typeorm';

export class AddEmailAndPassword1797500000000 implements MigrationInterface {
  name = 'AddEmailAndPassword1797500000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    // Stored in lower case. Null until registration is completed.
    await queryRunner.query('ALTER TABLE users ADD COLUMN email varchar(254)');
    await queryRunner.query(
      'CREATE UNIQUE INDEX uq_users_email ON users (email)',
    );
    // Not set by anything yet: e-mail verification comes with a mail provider.
    await queryRunner.query(
      'ALTER TABLE users ADD COLUMN email_verified_at timestamptz',
    );
    await queryRunner.query(
      'ALTER TABLE users ADD COLUMN password_hash varchar(255)',
    );
    // Wrong passwords in a row, and until when sign-in is refused for them.
    await queryRunner.query(
      'ALTER TABLE users ADD COLUMN failed_logins integer NOT NULL DEFAULT 0',
    );
    await queryRunner.query(
      'ALTER TABLE users ADD COLUMN locked_until timestamptz',
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query('ALTER TABLE users DROP COLUMN locked_until');
    await queryRunner.query('ALTER TABLE users DROP COLUMN failed_logins');
    await queryRunner.query('ALTER TABLE users DROP COLUMN password_hash');
    await queryRunner.query('ALTER TABLE users DROP COLUMN email_verified_at');
    await queryRunner.query('DROP INDEX uq_users_email');
    await queryRunner.query('ALTER TABLE users DROP COLUMN email');
  }
}
