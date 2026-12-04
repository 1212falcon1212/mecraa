import '../../l10n/app_localizations.dart';
import 'photo_picker.dart';

/// User-facing explanation of a [PhotoPickFailure].
String photoPickFailureMessage(
  AppLocalizations l10n,
  PhotoPickFailure failure,
) {
  return switch (failure.code) {
    PhotoPickFailureCode.denied => l10n.photoPickDenied,
    PhotoPickFailureCode.tooLarge => l10n.photoPickTooLarge,
    PhotoPickFailureCode.unknown => l10n.photoPickUnknown,
  };
}
