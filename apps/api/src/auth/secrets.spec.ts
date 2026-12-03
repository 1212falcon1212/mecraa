import {
  digestsEqual,
  generateOtpCode,
  generateRefreshSecret,
  hashOtpCode,
  hashRefreshSecret,
  OTP_LENGTH,
} from './secrets.js';

describe('verification code', () => {
  it('is always six digits, including leading zeros', () => {
    for (let i = 0; i < 500; i++) {
      expect(generateOtpCode()).toMatch(new RegExp(`^\\d{${OTP_LENGTH}}$`));
    }
  });

  it('hash depends on the key, the phone number and the code', () => {
    const base = hashOtpCode('key', '+905321234567', '123456');

    expect(base).toMatch(/^[0-9a-f]{64}$/);
    expect(hashOtpCode('key', '+905321234567', '123456')).toBe(base);
    expect(hashOtpCode('other', '+905321234567', '123456')).not.toBe(base);
    expect(hashOtpCode('key', '+905321234568', '123456')).not.toBe(base);
    expect(hashOtpCode('key', '+905321234567', '123457')).not.toBe(base);
  });
});

describe('refresh secret', () => {
  it('is random and hashes to a hex digest', () => {
    const first = generateRefreshSecret();
    const second = generateRefreshSecret();

    expect(first).not.toBe(second);
    expect(first.length).toBeGreaterThanOrEqual(43);
    expect(hashRefreshSecret(first)).toMatch(/^[0-9a-f]{64}$/);
    expect(hashRefreshSecret(first)).not.toBe(hashRefreshSecret(second));
  });
});

describe('digestsEqual', () => {
  it('compares hex digests', () => {
    const digest = hashRefreshSecret('a');

    expect(digestsEqual(digest, digest)).toBe(true);
    expect(digestsEqual(digest, hashRefreshSecret('b'))).toBe(false);
    expect(digestsEqual(digest, 'abcd')).toBe(false);
  });
});
