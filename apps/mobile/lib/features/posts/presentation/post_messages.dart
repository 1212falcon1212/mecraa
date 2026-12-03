import '../../../l10n/app_localizations.dart';
import '../data/photo_picker.dart';
import '../domain/post_failure.dart';

/// User-facing explanation of a [PostFailure].
String postFailureMessage(AppLocalizations l10n, PostFailure failure) {
  return switch (failure.code) {
    PostFailureCode.photoTooLarge => l10n.postErrorPhotoTooLarge,
    PostFailureCode.photoUnsupported => l10n.postErrorPhotoUnsupported,
    PostFailureCode.photoRejected => l10n.postErrorPhotoRejected,
    PostFailureCode.placeUnavailable => l10n.postErrorPlaceUnavailable,
    PostFailureCode.districtRequired => l10n.postErrorDistrictRequired,
    PostFailureCode.notFound => l10n.postErrorNotFound,
    PostFailureCode.invalid => l10n.postErrorInvalid,
    PostFailureCode.network => l10n.postErrorNetwork,
    PostFailureCode.unknown => l10n.postErrorUnknown,
  };
}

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
