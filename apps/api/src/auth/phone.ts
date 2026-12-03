/** Turkish mobile number in E.164 form, the only format stored. */
export const TR_MOBILE_E164 = /^\+905\d{9}$/;

const TR_MOBILE_INPUT = /^(?:\+90|0090|90|0)?(5\d{9})$/;

/**
 * Normalizes a Turkish mobile number typed in any common form
 * ("0532 123 45 67", "5321234567", "+90 532 123 45 67") to E.164.
 * Returns null for anything else.
 */
export function normalizeTurkishMobile(input: unknown): string | null {
  if (typeof input !== 'string') {
    return null;
  }
  const match = TR_MOBILE_INPUT.exec(input.replace(/[\s\-()]/g, ''));
  return match ? `+90${match[1]}` : null;
}
