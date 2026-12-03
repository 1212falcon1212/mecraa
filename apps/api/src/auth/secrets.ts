import {
  createHash,
  createHmac,
  randomBytes,
  randomInt,
  timingSafeEqual,
} from 'node:crypto';

export const OTP_LENGTH = 6;

/** Uniformly random numeric code, zero-padded to OTP_LENGTH digits. */
export function generateOtpCode(): string {
  return randomInt(0, 10 ** OTP_LENGTH)
    .toString()
    .padStart(OTP_LENGTH, '0');
}

/**
 * Keyed hash of a code, bound to the phone number it was sent to. A six-digit
 * code has too little entropy for a plain hash to protect it if the table
 * leaks, hence the server-side key.
 */
export function hashOtpCode(
  secret: string,
  phone: string,
  code: string,
): string {
  return createHmac('sha256', secret).update(`${phone}:${code}`).digest('hex');
}

export function generateRefreshSecret(): string {
  return randomBytes(32).toString('base64url');
}

/** Refresh secrets are 256 bits of randomness, so a plain hash is enough. */
export function hashRefreshSecret(secret: string): string {
  return createHash('sha256').update(secret).digest('hex');
}

/** Constant-time comparison of two hex digests. */
export function digestsEqual(a: string, b: string): boolean {
  const left = Buffer.from(a, 'hex');
  const right = Buffer.from(b, 'hex');
  return left.length === right.length && timingSafeEqual(left, right);
}
