import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/features/auth/domain/auth_failure.dart';

DioException _apiError(int status, Map<String, dynamic> body) {
  final request = RequestOptions(path: '/auth/otp/verify');
  return DioException(
    requestOptions: request,
    response: Response(requestOptions: request, statusCode: status, data: body),
  );
}

void main() {
  test('maps every API error code', () {
    const codes = {
      'otp_invalid': AuthFailureCode.codeInvalid,
      'otp_expired': AuthFailureCode.codeExpired,
      'otp_attempts_exceeded': AuthFailureCode.attemptsExceeded,
      'otp_resend_too_soon': AuthFailureCode.resendTooSoon,
      'otp_rate_limited': AuthFailureCode.rateLimited,
      'sms_unavailable': AuthFailureCode.smsUnavailable,
      'account_suspended': AuthFailureCode.accountSuspended,
      'something_new': AuthFailureCode.unknown,
    };
    for (final MapEntry(key: apiCode, value: expected) in codes.entries) {
      expect(
        AuthFailure.fromDio(_apiError(400, {'code': apiCode})).code,
        expected,
        reason: apiCode,
      );
    }
  });

  test('carries attempts left and retry delay', () {
    final invalid = AuthFailure.fromDio(
      _apiError(400, {'code': 'otp_invalid', 'attemptsLeft': 3}),
    );
    final tooSoon = AuthFailure.fromDio(
      _apiError(429, {'code': 'otp_resend_too_soon', 'retryAfterSeconds': 42}),
    );

    expect(invalid.attemptsLeft, 3);
    expect(tooSoon.retryAfterSeconds, 42);
  });

  test('treats a missing response as a network failure', () {
    final failure = AuthFailure.fromDio(
      DioException(
        requestOptions: RequestOptions(path: '/auth/otp/request'),
        type: DioExceptionType.connectionError,
      ),
    );

    expect(failure.code, AuthFailureCode.network);
  });
}
