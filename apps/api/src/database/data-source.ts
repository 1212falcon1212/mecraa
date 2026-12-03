import { existsSync } from 'node:fs';
import { DataSource } from 'typeorm';
import { ENV_FILE_PATH, validateEnv } from '../config/env.validation.js';
import { buildTypeOrmOptions } from '../config/typeorm.config.js';

// Entry point for the TypeORM CLI only; the application itself connects
// through TypeOrmModule in AppModule.
if (existsSync(ENV_FILE_PATH)) {
  process.loadEnvFile(ENV_FILE_PATH);
}

export default new DataSource(buildTypeOrmOptions(validateEnv(process.env)));
