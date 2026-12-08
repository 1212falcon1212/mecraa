import { randomBytes, scrypt, timingSafeEqual } from 'node:crypto';

export const PASSWORD_MIN_LENGTH = 8;
export const PASSWORD_MAX_LENGTH = 128;

// scrypt with the parameters OWASP lists for it (N=2^15, r=8, p=3). They are
// written into every hash, so they can be raised without a migration.
const COST_LOG2 = 15;
const BLOCK_SIZE = 8;
const PARALLELIZATION = 3;
const KEY_LENGTH = 32;
const SALT_LENGTH = 16;

function derive(
  password: string,
  salt: Buffer,
  costLog2: number,
  blockSize: number,
  parallelization: number,
  keyLength: number,
): Promise<Buffer> {
  return new Promise((resolve, reject) => {
    scrypt(
      password.normalize('NFKC'),
      salt,
      keyLength,
      {
        N: 2 ** costLog2,
        r: blockSize,
        p: parallelization,
        maxmem: 256 * 2 ** costLog2 * blockSize,
      },
      (error, key) => {
        if (error) {
          reject(error);
        } else {
          resolve(key);
        }
      },
    );
  });
}

/** `scrypt$<log2 N>$<r>$<p>$<salt>$<key>`, salt and key in base64url. */
export async function hashPassword(password: string): Promise<string> {
  const salt = randomBytes(SALT_LENGTH);
  const key = await derive(
    password,
    salt,
    COST_LOG2,
    BLOCK_SIZE,
    PARALLELIZATION,
    KEY_LENGTH,
  );
  return [
    'scrypt',
    COST_LOG2,
    BLOCK_SIZE,
    PARALLELIZATION,
    salt.toString('base64url'),
    key.toString('base64url'),
  ].join('$');
}

/**
 * Whether `password` is the one `hash` was made from. A null hash (no
 * password set, or no such account) still does the work of a comparison,
 * so the answer takes as long either way.
 */
export async function verifyPassword(
  password: string,
  hash: string | null,
): Promise<boolean> {
  const parts = (hash ?? '').split('$');
  const [scheme, cost, blockSize, parallelization, salt, key] = parts;
  if (parts.length !== 6 || scheme !== 'scrypt') {
    await derive(
      password,
      Buffer.alloc(SALT_LENGTH),
      COST_LOG2,
      BLOCK_SIZE,
      PARALLELIZATION,
      KEY_LENGTH,
    );
    return false;
  }
  const expected = Buffer.from(key, 'base64url');
  const actual = await derive(
    password,
    Buffer.from(salt, 'base64url'),
    Number(cost),
    Number(blockSize),
    Number(parallelization),
    expected.length,
  );
  return timingSafeEqual(actual, expected);
}
