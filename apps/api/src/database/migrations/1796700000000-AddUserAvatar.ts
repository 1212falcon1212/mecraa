import type { MigrationInterface, QueryRunner } from 'typeorm';

export class AddUserAvatar1796700000000 implements MigrationInterface {
  name = 'AddUserAvatar1796700000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      ALTER TABLE media_assets
        DROP CONSTRAINT chk_media_assets_kind,
        ADD CONSTRAINT chk_media_assets_kind
          CHECK (kind IN ('photo', 'avatar'))
    `);
    await queryRunner.query(`
      ALTER TABLE users
        ADD COLUMN avatar_media_id uuid,
        ADD CONSTRAINT fk_users_avatar_media
          FOREIGN KEY (avatar_media_id) REFERENCES media_assets (id)
          ON DELETE SET NULL
    `);
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`ALTER TABLE users DROP COLUMN avatar_media_id`);
    await queryRunner.query(`DELETE FROM media_assets WHERE kind = 'avatar'`);
    await queryRunner.query(`
      ALTER TABLE media_assets
        DROP CONSTRAINT chk_media_assets_kind,
        ADD CONSTRAINT chk_media_assets_kind CHECK (kind IN ('photo'))
    `);
  }
}
