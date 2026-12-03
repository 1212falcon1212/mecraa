import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../domain/health_status.dart';

class HealthRepository {
  const HealthRepository(this._dio);

  final Dio _dio;

  /// Calls `GET /health`.
  ///
  /// A 503 still carries a health body (database down), so it is returned as
  /// a status rather than thrown. Network failures surface as [DioException].
  Future<HealthStatus> fetch() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/health',
      options: Options(
        validateStatus: (status) => status == 200 || status == 503,
      ),
    );
    return HealthStatus.fromJson(response.data ?? const {});
  }
}

final healthRepositoryProvider = Provider<HealthRepository>((ref) {
  return HealthRepository(ref.watch(dioProvider));
});
