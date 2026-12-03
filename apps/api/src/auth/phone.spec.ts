import { normalizeTurkishMobile, TR_MOBILE_E164 } from './phone.js';

describe('normalizeTurkishMobile', () => {
  it.each([
    ['5321234567', '+905321234567'],
    ['05321234567', '+905321234567'],
    ['+905321234567', '+905321234567'],
    ['905321234567', '+905321234567'],
    ['00905321234567', '+905321234567'],
    ['0532 123 45 67', '+905321234567'],
    ['+90 (532) 123-45-67', '+905321234567'],
  ])('normalizes %s', (input, expected) => {
    expect(normalizeTurkishMobile(input)).toBe(expected);
    expect(expected).toMatch(TR_MOBILE_E164);
  });

  it.each([
    ['', 'empty'],
    ['532123456', 'too short'],
    ['53212345678', 'too long'],
    ['2121234567', 'landline'],
    ['+15551234567', 'foreign number'],
    ['532123456a', 'letters'],
  ])('rejects %s (%s)', (input) => {
    expect(normalizeTurkishMobile(input)).toBeNull();
  });

  it('rejects non-string input', () => {
    expect(normalizeTurkishMobile(5321234567)).toBeNull();
    expect(normalizeTurkishMobile(undefined)).toBeNull();
  });
});
