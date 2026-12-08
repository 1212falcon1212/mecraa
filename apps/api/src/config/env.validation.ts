import { resolve } from 'node:path';
import { plainToInstance } from 'class-transformer';
import {
  IsIn,
  IsInt,
  IsNotEmpty,
  IsString,
  IsUrl,
  Max,
  Min,
  MinLength,
  validateSync,
} from 'class-validator';

/** The single env file at the repository root, shared with Docker Compose. */
export const ENV_FILE_PATH = resolve(import.meta.dirname, '../../../../.env');

export class EnvironmentVariables {
  @IsIn(['development', 'test', 'production'])
  NODE_ENV: 'development' | 'test' | 'production' = 'development';

  @IsInt()
  @Min(1)
  @Max(65535)
  API_PORT: number = 3100;

  @IsString()
  @IsNotEmpty()
  POSTGRES_HOST: string;

  @IsInt()
  @Min(1)
  @Max(65535)
  POSTGRES_PORT: number;

  @IsString()
  @IsNotEmpty()
  POSTGRES_USER: string;

  @IsString()
  @IsNotEmpty()
  POSTGRES_PASSWORD: string;

  @IsString()
  @IsNotEmpty()
  POSTGRES_DB: string;

  /** Signs access tokens and keys the hash of verification codes. */
  @IsString()
  @MinLength(32)
  JWT_SECRET: string;

  @IsInt()
  @Min(60)
  ACCESS_TOKEN_TTL_SECONDS: number = 900;

  @IsInt()
  @Min(1)
  REFRESH_TOKEN_TTL_DAYS: number = 30;

  @IsInt()
  @Min(30)
  OTP_TTL_SECONDS: number = 180;

  @IsInt()
  @Min(1)
  OTP_MAX_ATTEMPTS: number = 5;

  @IsInt()
  @Min(0)
  OTP_RESEND_INTERVAL_SECONDS: number = 60;

  @IsInt()
  @Min(1)
  OTP_MAX_PER_HOUR: number = 5;

  /** Wrong passwords in a row that lock password sign-in for an account. */
  @IsInt()
  @Min(1)
  LOGIN_MAX_ATTEMPTS: number = 5;

  @IsInt()
  @Min(1)
  LOGIN_LOCK_SECONDS: number = 900;

  /**
   * What one person's first like, comment and share on a post add to the
   * author's engagement score.
   */
  @IsInt()
  @Min(0)
  ENGAGEMENT_POINTS_LIKE: number = 1;

  @IsInt()
  @Min(0)
  ENGAGEMENT_POINTS_COMMENT: number = 3;

  @IsInt()
  @Min(0)
  ENGAGEMENT_POINTS_SHARE: number = 5;

  /** S3-compatible object storage that keeps uploaded media. */
  @IsUrl({ require_tld: false })
  S3_ENDPOINT: string;

  @IsString()
  @IsNotEmpty()
  S3_REGION: string = 'us-east-1';

  @IsString()
  @IsNotEmpty()
  S3_BUCKET: string;

  @IsString()
  @IsNotEmpty()
  S3_ACCESS_KEY_ID: string;

  @IsString()
  @IsNotEmpty()
  S3_SECRET_ACCESS_KEY: string;

  /** Address clients download media from: the bucket itself or a CDN. */
  @IsUrl({ require_tld: false })
  MEDIA_PUBLIC_BASE_URL: string;

  /** Meilisearch, which answers people, place and post searches. */
  @IsUrl({ require_tld: false })
  MEILI_HOST: string;

  @IsString()
  @IsNotEmpty()
  MEILI_MASTER_KEY: string;

  /** Keeps the indexes of several environments apart on one instance. */
  @IsString()
  @IsNotEmpty()
  MEILI_INDEX_PREFIX: string = 'mecraa';
}

/** Validates raw environment values at startup and fails fast on bad config. */
export function validateEnv(
  config: Record<string, unknown>,
): EnvironmentVariables {
  const validated = plainToInstance(EnvironmentVariables, config, {
    enableImplicitConversion: true,
    exposeDefaultValues: true,
  });
  const errors = validateSync(validated, { skipMissingProperties: false });

  if (errors.length > 0) {
    const details = errors
      .map((error) => Object.values(error.constraints ?? {}).join(', '))
      .join('; ');
    throw new Error(`Invalid environment configuration: ${details}`);
  }

  return validated;
}
