import '../../../l10n/app_localizations.dart';
import '../domain/profile.dart';
import '../domain/profile_failure.dart';

/// User-facing explanation of a [ProfileFailure].
String profileFailureMessage(AppLocalizations l10n, ProfileFailure failure) {
  return switch (failure.code) {
    ProfileFailureCode.usernameTaken => l10n.profileUsernameTaken,
    ProfileFailureCode.usernameReserved => l10n.profileUsernameReserved,
    ProfileFailureCode.emailTaken => l10n.profileEmailTaken,
    ProfileFailureCode.photoTooLarge => l10n.postErrorPhotoTooLarge,
    ProfileFailureCode.photoUnsupported => l10n.postErrorPhotoUnsupported,
    ProfileFailureCode.userNotFound => l10n.userProfileNotFoundTitle,
    ProfileFailureCode.invalid => l10n.profileErrorInvalid,
    ProfileFailureCode.network => l10n.profileErrorNetwork,
    ProfileFailureCode.unknown => l10n.profileErrorUnknown,
  };
}

/// Explanation of why a username cannot be used; null when it can.
String? usernameStatusMessage(AppLocalizations l10n, UsernameStatus status) {
  return switch (status) {
    UsernameStatus.available => null,
    UsernameStatus.invalid => l10n.profileUsernameInvalid,
    UsernameStatus.reserved => l10n.profileUsernameReserved,
    UsernameStatus.taken => l10n.profileUsernameTaken,
  };
}
