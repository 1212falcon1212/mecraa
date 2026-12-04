import type { MigrationInterface, QueryRunner } from 'typeorm';

export class AddShowPresence1797200000000 implements MigrationInterface {
  name = 'AddShowPresence1797200000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(
      'ALTER TABLE users ADD COLUMN show_presence boolean NOT NULL DEFAULT true',
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query('ALTER TABLE users DROP COLUMN show_presence');
  }
}
