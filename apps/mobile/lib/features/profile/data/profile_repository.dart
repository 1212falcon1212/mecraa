import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/media/photo_picker.dart';
import '../../../core/network/dio_provider.dart';
import '../domain/profile.dart';
import '../domain/profile_failure.dart';

class ProfileRepository {
  const ProfileRepository(this._dio);

  final Dio _dio;

  /// Throws [ProfileFailure].
  Future<MyProfile> fetchMine() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/users/me');
      return MyProfile.fromJson(response.data!);
    } on DioException catch (error) {
      throw ProfileFailure.fromDio(error);
    }
  }

  /// The public profile of the user called [username]. Throws
  /// [ProfileFailure]; `userNotFound` when there is no such visible user.
  Future<PublicProfile> fetchByUsername(String username) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/users/by-username/${Uri.encodeComponent(username)}',
      );
      return PublicProfile.fromJson(response.data!);
    } on DioException catch (error) {
      throw ProfileFailure.fromDio(error);
    }
  }

  /// Saves the fields that are not null. An empty [bio] clears it.
  /// Throws [ProfileFailure].
  Future<MyProfile> update({
    String? username,
    String? displayName,
    String? bio,
    String? email,
  }) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/users/me',
        data: {
          'username': ?username,
          'displayName': ?displayName,
          'bio': ?bio,
          'email': ?email,
        },
      );
      return MyProfile.fromJson(response.data!);
    } on DioException catch (error) {
      throw ProfileFailure.fromDio(error);
    }
  }

  /// Large uploads on a mobile connection need longer than the default.
  static const Duration _uploadTimeout = Duration(seconds: 60);

  /// Makes [photo] the profile photo; the API crops it to the avatar card.
  /// Throws [ProfileFailure].
  Future<MyProfile> setAvatar(PickedPhoto photo) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/users/me/avatar',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(photo.bytes, filename: photo.name),
        }),
        options: Options(
          sendTimeout: _uploadTimeout,
          receiveTimeout: _uploadTimeout,
        ),
      );
      return MyProfile.fromJson(response.data!);
    } on DioException catch (error) {
      throw ProfileFailure.fromDio(error);
    }
  }

  /// Throws [ProfileFailure].
  Future<MyProfile> removeAvatar() async {
    try {
      final response = await _dio.delete<Map<String, dynamic>>(
        '/users/me/avatar',
      );
      return MyProfile.fromJson(response.data!);
    } on DioException catch (error) {
      throw ProfileFailure.fromDio(error);
    }
  }

  /// Whether the signed-in user could take [username]. Throws
  /// [ProfileFailure].
  Future<UsernameStatus> checkUsername(String username) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/users/username-availability',
        queryParameters: {'username': username},
      );
      final body = response.data!;
      if (body['available'] == true) return UsernameStatus.available;
      return switch (body['reason']) {
        'reserved' => UsernameStatus.reserved,
        'taken' => UsernameStatus.taken,
        _ => UsernameStatus.invalid,
      };
    } on DioException catch (error) {
      throw ProfileFailure.fromDio(error);
    }
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(ref.watch(dioProvider));
});
