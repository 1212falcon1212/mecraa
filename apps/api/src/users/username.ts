export const USERNAME_MIN_LENGTH = 3;
export const USERNAME_MAX_LENGTH = 30;

/**
 * Lower-case ASCII letters, digits, dots and underscores. A dot may not
 * start or end the name, nor follow another dot.
 */
export const USERNAME_PATTERN = /^(?!\.)(?!.*\.\.)[a-z0-9._]{3,30}(?<!\.)$/;

/** Names that could pass for Mecraa itself or collide with app routes. */
const RESERVED_USERNAMES = new Set([
  'admin',
  'administrator',
  'api',
  'destek',
  'help',
  'iletisim',
  'kentduvari',
  'me',
  'mecraa',
  'mecraa.app',
  'mecraa_resmi',
  'moderator',
  'network',
  'official',
  'resmi',
  'root',
  'support',
  'system',
  'yardim',
  'yemek',
  'yonetim',
]);

/** Usernames are compared and stored in lower case. */
export function normalizeUsername(value: string): string {
  return value.trim().toLowerCase();
}

export function isValidUsername(username: string): boolean {
  return USERNAME_PATTERN.test(username);
}

export function isReservedUsername(username: string): boolean {
  return RESERVED_USERNAMES.has(username);
}
