import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/features/auth/data/auth_interceptor.dart';
import 'package:mecraa/features/auth/domain/auth_models.dart';

import '../../support/fakes.dart';

typedef _Handler = ResponseBody Function(RequestOptions options);

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final _Handler _handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  late InMemorySessionStore store;
  late int expiredCalls;

  /// Builds a client whose API accepts only [validAccessToken].
  ({Dio dio, _FakeAdapter adapter}) client({
    required String validAccessToken,
    ResponseBody Function()? onRefresh,
  }) {
    final adapter = _FakeAdapter((options) {
      if (options.path == AuthInterceptor.refreshPath) {
        return onRefresh?.call() ??
            _json(200, {
              'accessToken': 'access-2',
              'refreshToken': 'refresh-2',
            });
      }
      final ok = options.headers['Authorization'] == 'Bearer $validAccessToken';
      return ok
          ? _json(200, {'ok': true})
          : _json(401, {'code': 'unauthorized'});
    });
    final base = BaseOptions(baseUrl: 'http://api.test');
    final refreshClient = Dio(base)..httpClientAdapter = adapter;
    final dio = Dio(base)
      ..httpClientAdapter = adapter
      ..interceptors.add(
        AuthInterceptor(
          store: store,
          refreshClient: refreshClient,
          onSessionExpired: () => expiredCalls++,
        ),
      );
    return (dio: dio, adapter: adapter);
  }

  setUp(() {
    store = InMemorySessionStore(testSession);
    expiredCalls = 0;
  });

  test('sends the access token on API requests', () async {
    final (:dio, :adapter) = client(validAccessToken: 'access-1');

    final response = await dio.get<Map<String, dynamic>>('/users/me');

    expect(response.statusCode, 200);
    expect(adapter.requests.single.headers['Authorization'], 'Bearer access-1');
  });

  test(
    'does not send a token to sign-in endpoints or when signed out',
    () async {
      final (:dio, :adapter) = client(validAccessToken: 'access-1');

      await dio
          .post<void>('/auth/otp/request', data: {'phone': '+905321234567'})
          .catchError(
            (Object _) => Response<void>(requestOptions: RequestOptions()),
          );
      store.session = null;
      await dio
          .get<void>('/users/me')
          .catchError(
            (Object _) => Response<void>(requestOptions: RequestOptions()),
          );

      expect(adapter.requests[0].headers.containsKey('Authorization'), isFalse);
      expect(adapter.requests[1].headers.containsKey('Authorization'), isFalse);
      expect(expiredCalls, 0);
    },
  );

  test('repeats a multipart upload after refreshing the tokens', () async {
    final (:dio, :adapter) = client(validAccessToken: 'access-2');

    final response = await dio.post<Map<String, dynamic>>(
      '/media/photos',
      data: FormData.fromMap({
        'file': MultipartFile.fromBytes([1, 2, 3], filename: 'photo.jpg'),
      }),
    );

    expect(response.data, {'ok': true});
    expect(adapter.requests.map((r) => r.path), [
      '/media/photos',
      AuthInterceptor.refreshPath,
      '/media/photos',
    ]);
    final retried = adapter.requests.last.data as FormData;
    expect(retried.files.single.value.filename, 'photo.jpg');
  });

  test(
    'refreshes once on 401, stores the new tokens and repeats the request',
    () async {
      final (:dio, :adapter) = client(validAccessToken: 'access-2');

      final response = await dio.get<Map<String, dynamic>>('/users/me');

      expect(response.data, {'ok': true});
      expect(adapter.requests.map((r) => r.path), [
        '/users/me',
        AuthInterceptor.refreshPath,
        '/users/me',
      ]);
      expect(adapter.requests[1].data, {'refreshToken': 'refresh-1'});
      expect(store.session?.tokens.accessToken, 'access-2');
      expect(store.session?.tokens.refreshToken, 'refresh-2');
      expect(store.session?.user.id, testUser.id);
      expect(expiredCalls, 0);
    },
  );

  test('parallel requests share a single refresh', () async {
    final (:dio, :adapter) = client(validAccessToken: 'access-2');

    final responses = await Future.wait([
      dio.get<Map<String, dynamic>>('/users/me'),
      dio.get<Map<String, dynamic>>('/feed'),
      dio.get<Map<String, dynamic>>('/orders'),
    ]);

    expect(responses.every((r) => r.statusCode == 200), isTrue);
    expect(
      adapter.requests.where((r) => r.path == AuthInterceptor.refreshPath),
      hasLength(1),
    );
  });

  test('signs out when the refresh token is rejected', () async {
    final (:dio, adapter: _) = client(
      validAccessToken: 'access-2',
      onRefresh: () => _json(401, {'code': 'session_expired'}),
    );

    await expectLater(
      dio.get<void>('/users/me'),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          401,
        ),
      ),
    );
    expect(store.session, isNull);
    expect(expiredCalls, 1);
  });

  test('keeps the session when the refresh fails for another reason', () async {
    final (:dio, adapter: _) = client(
      validAccessToken: 'access-2',
      onRefresh: () => _json(503, {'status': 'error'}),
    );

    await expectLater(dio.get<void>('/users/me'), throwsA(isA<DioException>()));
    expect(store.session?.tokens.refreshToken, 'refresh-1');
    expect(expiredCalls, 0);
  });

  test('does not loop when the repeated request is rejected again', () async {
    final (:dio, :adapter) = client(validAccessToken: 'never-valid');

    await expectLater(dio.get<void>('/users/me'), throwsA(isA<DioException>()));
    expect(adapter.requests, hasLength(3));
    // The tokens were refreshed, so the session itself is still valid.
    expect(store.session, isA<StoredSession>());
    expect(expiredCalls, 0);
  });
}
