import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_interceptor.dart';
import '../../features/auth/data/session_store.dart';
import '../../features/auth/presentation/session_controller.dart';
import '../config/env.dart';

BaseOptions _baseOptions() => BaseOptions(
  baseUrl: Env.apiBaseUrl,
  connectTimeout: const Duration(seconds: 5),
  receiveTimeout: const Duration(seconds: 10),
);

/// Shared HTTP client for the Mecraa API. Sends the access token when the
/// user is signed in and refreshes it transparently.
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(_baseOptions());
  final refreshClient = Dio(_baseOptions());
  dio.interceptors.add(
    AuthInterceptor(
      store: ref.watch(sessionStoreProvider),
      refreshClient: refreshClient,
      onSessionExpired: () =>
          ref.read(sessionControllerProvider.notifier).expire(),
    ),
  );
  ref.onDispose(() {
    dio.close();
    refreshClient.close();
  });
  return dio;
});
