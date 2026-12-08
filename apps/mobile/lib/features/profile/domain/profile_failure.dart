import 'package:dio/dio.dart';

enum ProfileFailureCode {
  usernameTaken,
  usernameReserved,
  emailTaken,
  photoTooLarge,
  photoUnsupported,

  /// No visible user has the requested username.
  userNotFound,

  /// The API rejected a field the form should have caught.
  invalid,
  network,
  unknown,
}

/// A profile request that did not succeed, in a form the UI can explain.
class ProfileFailure implements Exception {
  const ProfileFailure(this.code);

  /// Maps an API error (see `users.errors.ts` and `media.errors.ts` on the
  /// backend) or a
  /// transport error to a failure.
  factory ProfileFailure.fromDio(DioException error) {
    final response = error.response;
    if (response == null) {
      return const ProfileFailure(ProfileFailureCode.network);
    }
    final body = response.data;
    final code = body is Map ? body['code'] : null;
    return ProfileFailure(switch (code) {
      'username_taken' => ProfileFailureCode.usernameTaken,
      'username_reserved' => ProfileFailureCode.usernameReserved,
      'email_taken' => ProfileFailureCode.emailTaken,
      'user_not_found' => ProfileFailureCode.userNotFound,
      'photo_too_large' => ProfileFailureCode.photoTooLarge,
      'photo_unsupported' ||
      'photo_missing' => ProfileFailureCode.photoUnsupported,
      _ when response.statusCode == 413 => ProfileFailureCode.photoTooLarge,
      _ when response.statusCode == 400 => ProfileFailureCode.invalid,
      _ => ProfileFailureCode.unknown,
    });
  }

  final ProfileFailureCode code;

  @override
  String toString() => 'ProfileFailure(${code.name})';
}
