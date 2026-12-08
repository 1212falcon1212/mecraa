import '../../../l10n/app_localizations.dart';
import '../domain/auth_failure.dart';

/// User-facing explanation of an [AuthFailure].
String authFailureMessage(AppLocalizations l10n, AuthFailure failure) {
  return switch (failure.code) {
    AuthFailureCode.codeInvalid => l10n.authErrorCodeInvalid(
      failure.attemptsLeft ?? 0,
    ),
    AuthFailureCode.codeExpired => l10n.authErrorCodeExpired,
    AuthFailureCode.attemptsExceeded => l10n.authErrorAttempts,
    AuthFailureCode.resendTooSoon => l10n.authErrorResendTooSoon,
    AuthFailureCode.rateLimited => l10n.authErrorRateLimited,
    AuthFailureCode.smsUnavailable => l10n.authErrorSms,
    AuthFailureCode.accountSuspended => l10n.authErrorSuspended,
    AuthFailureCode.invalidCredentials => l10n.authErrorCredentials,
    AuthFailureCode.loginLocked => l10n.authErrorLocked(
      ((failure.retryAfterSeconds ?? 60) / 60).ceil(),
    ),
    AuthFailureCode.phoneRegistered => l10n.authErrorPhoneRegistered,
    AuthFailureCode.accountNotFound => l10n.authErrorAccountNotFound,
    AuthFailureCode.network => l10n.authErrorNetwork,
    AuthFailureCode.unknown => l10n.authErrorUnknown,
  };
}
