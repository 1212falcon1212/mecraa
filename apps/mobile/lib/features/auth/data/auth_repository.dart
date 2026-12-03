import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../domain/auth_failure.dart';
import '../domain/auth_models.dart';

class AuthRepository {
  const AuthRepository(this._dio);

  final Dio _dio;

  /// Asks the API to send a verification code. Throws [AuthFailure].
  Future<OtpChallenge> requestOtp(String phone) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/otp/request',
        data: {'phone': phone},
      );
      return OtpChallenge(
        phone: phone,
        resendInSeconds: (response.data!['resendInSeconds'] as num).toInt(),
      );
    } on DioException catch (error) {
      throw AuthFailure.fromDio(error);
    }
  }

  /// Verifies the code and returns the new session. Throws [AuthFailure].
  Future<StoredSession> verifyOtp({
    required String phone,
    required String code,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/otp/verify',
        data: {'phone': phone, 'code': code, 'platform': ?_platform},
      );
      final body = response.data!;
      return StoredSession(
        tokens: AuthTokens.fromJson(body),
        user: AuthUser.fromJson(body['user'] as Map<String, dynamic>),
      );
    } on DioException catch (error) {
      throw AuthFailure.fromDio(error);
    }
  }

  /// Ends this device's session on the server.
  Future<void> logout() => _dio.post<void>('/auth/logout');

  static String? get _platform => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'ios',
    TargetPlatform.android => 'android',
    _ => null,
  };
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(dioProvider));
});
