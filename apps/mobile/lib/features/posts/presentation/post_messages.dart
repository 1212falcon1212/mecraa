import '../../../l10n/app_localizations.dart';
import '../domain/post_failure.dart';

/// User-facing explanation of a [PostFailure].
String postFailureMessage(AppLocalizations l10n, PostFailure failure) {
  return switch (failure.code) {
    PostFailureCode.photoTooLarge => l10n.postErrorPhotoTooLarge,
    PostFailureCode.photoUnsupported => l10n.postErrorPhotoUnsupported,
    PostFailureCode.photoRejected => l10n.postErrorPhotoRejected,
    PostFailureCode.videoTooLarge => l10n.postErrorVideoTooLarge,
    PostFailureCode.videoTooLong => l10n.postErrorVideoTooLong,
    PostFailureCode.videoUnsupported => l10n.postErrorVideoUnsupported,
    PostFailureCode.videoFailed => l10n.postErrorVideoFailed,
    PostFailureCode.commentsDisabled => l10n.postErrorCommentsDisabled,
    PostFailureCode.shareNotAllowed => l10n.postErrorShareNotAllowed,
    PostFailureCode.placeUnavailable => l10n.postErrorPlaceUnavailable,
    PostFailureCode.districtRequired => l10n.postErrorDistrictRequired,
    PostFailureCode.notFound => l10n.postErrorNotFound,
    PostFailureCode.invalid => l10n.postErrorInvalid,
    PostFailureCode.network => l10n.postErrorNetwork,
    PostFailureCode.unknown => l10n.postErrorUnknown,
  };
}
