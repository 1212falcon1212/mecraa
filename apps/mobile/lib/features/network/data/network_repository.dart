import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../domain/connection.dart';

/// Connections and connection requests. Every method throws
/// [NetworkFailure].
class NetworkRepository {
  const NetworkRepository(this._dio);

  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (error) {
      throw NetworkFailure(offline: error.response == null);
    }
  }

  static String _id(String id) => Uri.encodeComponent(id);

  Future<ConnectionStanding> state(String userId) => _guard(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/network/status/${_id(userId)}',
    );
    return ConnectionStanding.fromJson(response.data!);
  });

  /// Asks [userId] to connect, or accepts if they have already asked.
  Future<ConnectionStanding> request(String userId) => _guard(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/network/requests',
      data: {'userId': userId},
    );
    return ConnectionStanding.fromJson(response.data!);
  });

  Future<void> accept(String requestId) => _guard(
    () => _dio.post<void>('/network/requests/${_id(requestId)}/accept'),
  );

  /// Declines a received request or withdraws a sent one.
  Future<void> removeRequest(String requestId) =>
      _guard(() => _dio.delete<void>('/network/requests/${_id(requestId)}'));

  Future<void> disconnect(String userId) =>
      _guard(() => _dio.delete<void>('/network/connections/${_id(userId)}'));

  /// Blocks [userId]; a connection or open request between the two ends.
  Future<void> block(String userId) =>
      _guard(() => _dio.put<void>('/network/blocks/${_id(userId)}'));

  Future<void> unblock(String userId) =>
      _guard(() => _dio.delete<void>('/network/blocks/${_id(userId)}'));

  Future<List<IncomingRequest>> incoming() => _guard(() async {
    final response = await _dio.get<List<dynamic>>('/network/requests');
    return [
      for (final item in response.data!)
        IncomingRequest.fromJson(item as Map<String, dynamic>),
    ];
  });

  /// The connections of [userId]: the signed-in user's own, or those of
  /// someone they are connected to. Anyone else's list is refused.
  Future<ConnectionPage> connectionsOf(String userId, {String? cursor}) =>
      _guard(() async {
        final response = await _dio.get<Map<String, dynamic>>(
          '/network/connections/of/${_id(userId)}',
          queryParameters: {'cursor': ?cursor},
        );
        return ConnectionPage.fromJson(response.data!);
      });

  Future<List<NetworkUser>> connections() => _guard(() async {
    final response = await _dio.get<List<dynamic>>('/network/connections');
    return [
      for (final item in response.data!)
        NetworkUser.fromJson(item as Map<String, dynamic>),
    ];
  });
}

final networkRepositoryProvider = Provider<NetworkRepository>((ref) {
  return NetworkRepository(ref.watch(dioProvider));
});
