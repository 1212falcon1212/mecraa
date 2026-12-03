import type { MigrationInterface, QueryRunner } from 'typeorm';

export class CreateDistricts1796400000000 implements MigrationInterface {
  name = 'CreateDistricts1796400000000';

  public async up(queryRunner: QueryRunner): Promise<void> {
    // Rows are loaded by `npm run geo:import`, not by this migration.
    await queryRunner.query(`
      CREATE TABLE districts (
        id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
        province_code smallint NOT NULL,
        province_name varchar(40) NOT NULL,
        name varchar(60) NOT NULL,
        boundary geography(MultiPolygon, 4326) NOT NULL,
        CONSTRAINT uq_districts_province_name UNIQUE (province_code, name),
        CONSTRAINT chk_districts_province_code CHECK (province_code > 0)
      )
    `);
    await queryRunner.query(
      'CREATE INDEX idx_districts_boundary ON districts USING GIST (boundary)',
    );

    // Only the district is kept for a user; coordinates are never stored.
    await queryRunner.query(`
      ALTER TABLE users
        ADD COLUMN district_id integer REFERENCES districts (id),
        ADD COLUMN district_source varchar(8),
        ADD COLUMN district_updated_at timestamptz,
        ADD CONSTRAINT chk_users_district_source
          CHECK (district_source IS NULL OR district_source IN ('gps', 'manual'))
    `);
    await queryRunner.query(
      'CREATE INDEX idx_users_district ON users (district_id)',
    );
  }

  public async down(queryRunner: QueryRunner): Promise<void> {
    await queryRunner.query(`
      ALTER TABLE users
        DROP COLUMN district_updated_at,
        DROP COLUMN district_source,
        DROP COLUMN district_id
    `);
    await queryRunner.query('DROP TABLE districts');
  }
}
