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
  Future<OtpChallenge> requestOtp(
    String phone, {
    OtpPurpose purpose = OtpPurpose.register,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/otp/request',
        data: {'phone': phone, 'purpose': purpose.name},
      );
      return OtpChallenge(
        phone: phone,
        purpose: purpose,
        resendInSeconds: (response.data!['resendInSeconds'] as num).toInt(),
      );
    } on DioException catch (error) {
      throw AuthFailure.fromDio(error);
    }
  }

  /// Verifies the code of a new account and returns its session. Throws
  /// [AuthFailure].
  Future<StoredSession> verifyOtp({
    required String phone,
    required String code,
  }) => _session('/auth/otp/verify', {'phone': phone, 'code': code});

  /// Signs in with a phone number, username or e-mail address and the
  /// password. Throws [AuthFailure].
  Future<StoredSession> login({
    required String identifier,
    required String password,
  }) =>
      _session('/auth/login', {'identifier': identifier, 'password': password});

  /// Replaces a forgotten password, proving the phone number with [code].
  /// Throws [AuthFailure].
  Future<StoredSession> resetPassword({
    required String phone,
    required String code,
    required String password,
  }) => _session('/auth/password/reset', {
    'phone': phone,
    'code': code,
    'password': password,
  });

  /// Sets the first password of the signed-in account. Throws
  /// [AuthFailure].
  Future<void> setPassword(String password) async {
    try {
      await _dio.put<void>('/auth/password', data: {'password': password});
    } on DioException catch (error) {
      throw AuthFailure.fromDio(error);
    }
  }

  Future<StoredSession> _session(String path, Map<String, String> data) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        path,
        data: {...data, 'platform': ?_platform},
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
