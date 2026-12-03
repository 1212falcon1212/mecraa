import type { MigrationInterface, QueryRunner } from 'typeorm';

export class CreateAuthTables1796300000000 implements MigrationInterface {
  name = 'CreateAuthTables1796300000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      CREATE TABLE users (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        phone varchar(16) NOT NULL,
        account_type varchar(16) NOT NULL DEFAULT 'individual',
        status varchar(16) NOT NULL DEFAULT 'active',
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now(),
        CONSTRAINT uq_users_phone UNIQUE (phone),
        CONSTRAINT chk_users_account_type
          CHECK (account_type IN ('individual', 'corporate')),
        CONSTRAINT chk_users_status CHECK (status IN ('active', 'suspended'))
      )
    `);

    await queryRunner.query(`
      CREATE TABLE otp_codes (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        phone varchar(16) NOT NULL,
        code_hash char(64) NOT NULL,
        expires_at timestamptz NOT NULL,
        attempts smallint NOT NULL DEFAULT 0,
        consumed_at timestamptz,
        created_at timestamptz NOT NULL DEFAULT now()
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_otp_codes_phone_created ON otp_codes (phone, created_at)',
    );

    await queryRunner.query(`
      CREATE TABLE devices (
        id uuid PRIMARY KEY,
        user_id uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
        refresh_token_hash char(64) NOT NULL,
        refresh_expires_at timestamptz NOT NULL,
        platform varchar(16),
        name varchar(100),
        last_used_at timestamptz NOT NULL,
        revoked_at timestamptz,
        created_at timestamptz NOT NULL DEFAULT now(),
        CONSTRAINT chk_devices_platform
          CHECK (platform IS NULL OR platform IN ('ios', 'android'))
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_devices_user ON devices (user_id)',
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query('DROP TABLE devices');
    await queryRunner.query('DROP TABLE otp_codes');
    await queryRunner.query('DROP TABLE users');
  }
}
