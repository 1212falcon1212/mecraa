import { join } from 'node:path';
import type { DataSourceOptions } from 'typeorm';
import type { EnvironmentVariables } from './env.validation.js';

export type DatabaseEnv = Pick<
  EnvironmentVariables,
  | 'POSTGRES_HOST'
  | 'POSTGRES_PORT'
  | 'POSTGRES_USER'
  | 'POSTGRES_PASSWORD'
  | 'POSTGRES_DB'
>;

/**
 * Single source of database options, used by both the Nest application and
 * the TypeORM CLI. The schema only ever changes through migrations.
 */
export function buildTypeOrmOptions(env: DatabaseEnv): DataSourceOptions {
  return {
    type: 'postgres',
    host: env.POSTGRES_HOST,
    port: env.POSTGRES_PORT,
    username: env.POSTGRES_USER,
    password: env.POSTGRES_PASSWORD,
    database: env.POSTGRES_DB,
    synchronize: false,
    migrationsRun: false,
    // Migrations are executed from compiled output (see package.json scripts).
    migrations: [join(import.meta.dirname, '../database/migrations/*.js')],
  };
}
