import {
  isReservedUsername,
  isValidUsername,
  normalizeUsername,
} from './username.js';

describe('username rules', () => {
  it.each([
    'kerem',
    'kerem.deniz',
    'kerem_deniz',
    'k3r',
    '_kerem_',
    'a'.repeat(30),
  ])('accepts %s', (username) => {
    expect(isValidUsername(username)).toBe(true);
  });

  it.each([
    ['too short', 'ab'],
    ['too long', 'a'.repeat(31)],
    ['upper case', 'Kerem'],
    ['Turkish letters', 'çağrı'],
    ['spaces', 'kerem deniz'],
    ['hyphen', 'kerem-deniz'],
    ['at sign', '@kerem'],
    ['leading dot', '.kerem'],
    ['trailing dot', 'kerem.'],
    ['double dot', 'kerem..deniz'],
    ['empty', ''],
  ])('rejects %s', (_label, username) => {
    expect(isValidUsername(username)).toBe(false);
  });

  it('normalises case and surrounding spaces', () => {
    expect(normalizeUsername('  Kerem.Deniz ')).toBe('kerem.deniz');
  });

  it('does not turn a dotted capital İ into a valid name', () => {
    expect(isValidUsername(normalizeUsername('İbrahim'))).toBe(false);
  });

  it('reserves names that could pass for Mecraa', () => {
    expect(isReservedUsername('mecraa')).toBe(true);
    expect(isReservedUsername('admin')).toBe(true);
    expect(isReservedUsername('kerem')).toBe(false);
  });
});
