import 'package:dio/dio.dart';

enum PostFailureCode {
  photoTooLarge,
  photoUnsupported,

  /// The uploaded photo can no longer be used; it has to be sent again.
  photoRejected,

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

  /// Maps an API error (see `posts.errors.ts` and `media.errors.ts` on the
  /// backend) or a transport error to a failure.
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
      'place_not_found' ||
      'place_outside_district' => PostFailureCode.placeUnavailable,
      'district_required' => PostFailureCode.districtRequired,
      'post_not_found' || 'user_not_found' => PostFailureCode.notFound,
      _ when response.statusCode == 413 => PostFailureCode.photoTooLarge,
      _ when response.statusCode == 400 => PostFailureCode.invalid,
      _ => PostFailureCode.unknown,
    });
  }

  final PostFailureCode code;

  @override
  String toString() => 'PostFailure(${code.name})';
}
