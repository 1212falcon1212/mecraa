import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/features/auth/domain/tr_phone.dart';

void main() {
  group('TrPhone.toE164', () {
    for (final input in [
      '5321234567',
      '532 123 45 67',
      '05321234567',
      '+90 532 123 45 67',
      '905321234567',
    ]) {
      test('accepts "$input"', () {
        expect(TrPhone.toE164(input), '+905321234567');
      });
    }

    for (final input in ['', '532123456', '2121234567', '+15551234567']) {
      test('rejects "$input"', () {
        expect(TrPhone.toE164(input), isNull);
      });
    }
  });

  test('display groups the number', () {
    expect(TrPhone.display('+905321234567'), '+90 532 123 45 67');
  });

  group('TrPhoneInputFormatter', () {
    String format(String text) {
      return const TrPhoneInputFormatter()
          .formatEditUpdate(
            TextEditingValue.empty,
            TextEditingValue(text: text),
          )
          .text;
    }

    test('groups digits while typing', () {
      expect(format('5'), '5');
      expect(format('5321'), '532 1');
      expect(format('5321234'), '532 123 4');
      expect(format('5321234567'), '532 123 45 67');
    });

    test('drops a pasted country code or trunk zero and extra digits', () {
      expect(format('05321234567'), '532 123 45 67');
      expect(format('+90 532 123 45 67'), '532 123 45 67');
      expect(format('53212345678999'), '532 123 45 67');
      expect(format('abc532'), '532');
    });
  });
}
