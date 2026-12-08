import 'package:dio/dio.dart';

import '../domain/auth_models.dart';
import 'session_store.dart';

/// Adds the access token to API requests and, when the API answers 401,
/// refreshes the tokens once and repeats the request.
///
/// Being a [QueuedInterceptor], errors are handled one at a time, so several
/// requests failing together trigger a single refresh.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required this._store,
    required this._refreshClient,
    required this._onSessionExpired,
  });

  static const String _authorization = 'Authorization';
  static const String _retried = 'auth.retried';
  static const String refreshPath = '/auth/refresh';

  /// Sign-in endpoints that are called without a session.
  static const List<String> _publicPaths = [
    '/auth/otp/',
    '/auth/login',
    '/auth/password/reset',
    refreshPath,
  ];

  final SessionStore _store;

  /// A client without this interceptor, used for the refresh call and for
  /// repeating the original request.
  final Dio _refreshClient;
  final void Function() _onSessionExpired;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isPublic(options.path)) {
      final session = await _store.read();
      if (session != null) {
        options.headers[_authorization] = _bearer(session.tokens);
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    final sentToken = request.headers[_authorization];
    if (err.response?.statusCode != 401 ||
        sentToken == null ||
        request.extra[_retried] == true) {
      return handler.next(err);
    }

    final session = await _store.read();
    if (session == null) {
      return handler.next(err);
    }

    var tokens = session.tokens;
    // Another request may have refreshed while this one was in flight.
    if (sentToken == _bearer(tokens)) {
      try {
        final response = await _refreshClient.post<Map<String, dynamic>>(
          refreshPath,
          data: {'refreshToken': tokens.refreshToken},
        );
        tokens = AuthTokens.fromJson(response.data!);
        await _store.write(session.withTokens(tokens));
      } on DioException catch (refreshError) {
        if (refreshError.response?.statusCode == 401) {
          await _store.clear();
          _onSessionExpired();
        }
        // Otherwise (offline, server error) keep the session and let the
        // original failure through.
        return handler.next(err);
      }
    }

    try {
      request.headers[_authorization] = _bearer(tokens);
      request.extra[_retried] = true;
      // A multipart body can be sent only once; repeat it from a copy.
      final body = request.data;
      if (body is FormData) {
        request.data = body.clone();
      }
      handler.resolve(await _refreshClient.fetch<dynamic>(request));
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  static bool _isPublic(String path) => _publicPaths.any(path.startsWith);

  static String _bearer(AuthTokens tokens) => 'Bearer ${tokens.accessToken}';
}
