import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  }) async {
    try {
      final response = await _dio.patch<Map<String, dynamic>>(
        '/users/me',
        data: {'username': ?username, 'displayName': ?displayName, 'bio': ?bio},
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
