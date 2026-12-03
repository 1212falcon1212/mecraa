import 'package:flutter/services.dart';

/// Turkish mobile numbers: the only kind accepted in the first release.
abstract final class TrPhone {
  static const String countryCode = '+90';
  static const int nationalLength = 10;

  static final RegExp _nonDigits = RegExp(r'\D');
  static final RegExp _national = RegExp(r'^(?:90|0)?(5\d{9})$');

  /// Converts user input ("532 123 45 67", "0532…", "+90 532…") to E.164,
  /// or returns null when it is not a Turkish mobile number.
  static String? toE164(String input) {
    final match = _national.firstMatch(input.replaceAll(_nonDigits, ''));
    return match == null ? null : '$countryCode${match.group(1)}';
  }

  /// Strips formatting, a pasted country code and the trunk zero, leaving at
  /// most [nationalLength] digits.
  static String nationalDigits(String input) {
    var digits = input.replaceAll(_nonDigits, '');
    if (digits.length > nationalLength && digits.startsWith('90')) {
      digits = digits.substring(2);
    }
    if (digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    return digits.length > nationalLength
        ? digits.substring(0, nationalLength)
        : digits;
  }

  /// Groups national digits as "532 123 45 67"; works on partial input.
  static String groupNational(String digits) {
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i == 3 || i == 6 || i == 8) buffer.write(' ');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  /// "+905321234567" → "+90 532 123 45 67".
  static String display(String e164) {
    if (!e164.startsWith(countryCode)) return e164;
    return '$countryCode ${groupNational(e164.substring(countryCode.length))}';
  }
}

/// Keeps a phone field formatted as "532 123 45 67" while the user types.
class TrPhoneInputFormatter extends TextInputFormatter {
  const TrPhoneInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = TrPhone.groupNational(TrPhone.nationalDigits(newValue.text));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
