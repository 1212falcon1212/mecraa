import { hashPassword, verifyPassword } from './password.js';

describe('password hashing', () => {
  it('accepts the password a hash was made from, and only that one', async () => {
    const hash = await hashPassword('correct horse');

    expect(hash.startsWith('scrypt$15$8$3$')).toBe(true);
    expect(hash).not.toContain('correct horse');
    await expect(verifyPassword('correct horse', hash)).resolves.toBe(true);
    await expect(verifyPassword('correct horsf', hash)).resolves.toBe(false);
  });

  it('salts, so the same password never hashes the same twice', async () => {
    expect(await hashPassword('same-password')).not.toBe(
      await hashPassword('same-password'),
    );
  });

  it('refuses when there is no hash to compare with', async () => {
    await expect(verifyPassword('anything', null)).resolves.toBe(false);
    await expect(verifyPassword('anything', 'garbage')).resolves.toBe(false);
  });
});
