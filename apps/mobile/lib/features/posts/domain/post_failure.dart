import 'package:dio/dio.dart';

enum PostFailureCode {
  photoTooLarge,
  photoUnsupported,

  /// The uploaded photo can no longer be used; it has to be sent again.
  photoRejected,

  videoTooLarge,
  videoTooLong,
  videoUnsupported,

  /// The video was uploaded but could not be turned into a playable one.
  videoFailed,
  commentsDisabled,

  /// The post is not public, or a recipient is not a connection.
  shareNotAllowed,

  /// The chosen place is gone or belongs to another district.
  placeUnavailable,
  districtRequired,
  notFound,

  /// The API rejected input the form should have caught.
  invalid,
  network,
  unknown,
}

/// A posts request that did not succeed, in a form the UI can explain.
class PostFailure implements Exception {
  const PostFailure(this.code);

  /// Maps an API error (see `posts.errors.ts`, `media.errors.ts` and
  /// `engagement.errors.ts` on the backend) or a transport error to a failure.
  factory PostFailure.fromDio(DioException error) {
    final response = error.response;
    if (response == null) {
      return const PostFailure(PostFailureCode.network);
    }
    final body = response.data;
    final code = body is Map ? body['code'] : null;
    return PostFailure(switch (code) {
      'photo_too_large' => PostFailureCode.photoTooLarge,
      'photo_unsupported' ||
      'photo_missing' => PostFailureCode.photoUnsupported,
      'media_invalid' => PostFailureCode.photoRejected,
      'video_too_large' => PostFailureCode.videoTooLarge,
      'video_too_long' => PostFailureCode.videoTooLong,
      'video_unsupported' ||
      'video_missing' => PostFailureCode.videoUnsupported,
      'media_processing' || 'media_not_found' => PostFailureCode.videoFailed,
      'comments_disabled' => PostFailureCode.commentsDisabled,
      'share_not_allowed' ||
      'share_recipient_invalid' => PostFailureCode.shareNotAllowed,
      'comment_not_found' || 'share_not_found' => PostFailureCode.notFound,
      'place_not_found' ||
      'place_outside_district' => PostFailureCode.placeUnavailable,
      'district_required' => PostFailureCode.districtRequired,
      'post_not_found' ||
      'story_not_found' ||
      'user_not_found' => PostFailureCode.notFound,
      _ when response.statusCode == 413 => PostFailureCode.photoTooLarge,
      _ when response.statusCode == 400 => PostFailureCode.invalid,
      _ => PostFailureCode.unknown,
    });
  }

  final PostFailureCode code;

  @override
  String toString() => 'PostFailure(${code.name})';
}
