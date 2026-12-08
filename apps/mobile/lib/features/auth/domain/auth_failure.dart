import 'package:dio/dio.dart';

enum AuthFailureCode {
  codeInvalid,
  codeExpired,
  attemptsExceeded,
  resendTooSoon,
  rateLimited,
  smsUnavailable,
  accountSuspended,

  /// Wrong password, or nobody signs in by that name.
  invalidCredentials,

  /// Too many wrong passwords; see [AuthFailure.retryAfterSeconds].
  loginLocked,

  /// The phone number already has an account with a password.
  phoneRegistered,

  /// No account uses the phone number.
  accountNotFound,
  network,
  unknown,
}

/// An auth request that did not succeed, in a form the UI can explain.
class AuthFailure implements Exception {
  const AuthFailure(this.code, {this.retryAfterSeconds, this.attemptsLeft});

  /// Maps an API error (see `auth.errors.ts` on the backend) or a transport
  /// error to a failure.
  factory AuthFailure.fromDio(DioException error) {
    final body = error.response?.data;
    if (body is! Map) {
      return AuthFailure(
        error.response == null
            ? AuthFailureCode.network
            : AuthFailureCode.unknown,
      );
    }

    final code = switch (body['code']) {
      'otp_invalid' => AuthFailureCode.codeInvalid,
      'otp_expired' => AuthFailureCode.codeExpired,
      'otp_attempts_exceeded' => AuthFailureCode.attemptsExceeded,
      'otp_resend_too_soon' => AuthFailureCode.resendTooSoon,
      'otp_rate_limited' => AuthFailureCode.rateLimited,
      'sms_unavailable' => AuthFailureCode.smsUnavailable,
      'account_suspended' => AuthFailureCode.accountSuspended,
      'invalid_credentials' => AuthFailureCode.invalidCredentials,
      'login_locked' => AuthFailureCode.loginLocked,
      'phone_registered' => AuthFailureCode.phoneRegistered,
      'account_not_found' => AuthFailureCode.accountNotFound,
      _ => AuthFailureCode.unknown,
    };
    return AuthFailure(
      code,
      retryAfterSeconds: _asInt(body['retryAfterSeconds']),
      attemptsLeft: _asInt(body['attemptsLeft']),
    );
  }

  final AuthFailureCode code;
  final int? retryAfterSeconds;
  final int? attemptsLeft;

  static int? _asInt(Object? value) => value is num ? value.toInt() : null;

  @override
  String toString() => 'AuthFailure(${code.name})';
}
