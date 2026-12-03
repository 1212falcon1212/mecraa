import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../domain/district.dart';
import '../domain/location_failure.dart';

class DistrictRepository {
  const DistrictRepository(this._dio);

  final Dio _dio;

  /// Resolves a position to its district and saves it as the user's
  /// district. The API keeps the district only. Throws [LocationFailure].
  Future<District> setFromPosition({
    required double latitude,
    required double longitude,
  }) {
    return _setDistrict({'latitude': latitude, 'longitude': longitude});
  }

  /// Saves a district picked by hand. Throws [LocationFailure].
  Future<District> setManually(int districtId) {
    return _setDistrict({'districtId': districtId});
  }

  /// Throws [LocationFailure].
  Future<List<Province>> provinces() async {
    final items = await _getList('/geo/provinces');
    return [for (final item in items) Province.fromJson(item)];
  }

  /// Throws [LocationFailure].
  Future<List<District>> districts(int provinceCode) async {
    final items = await _getList('/geo/provinces/$provinceCode/districts');
    return [for (final item in items) District.fromJson(item)];
  }

  // Coordinates travel in the request body, never in the URL.
  Future<District> _setDistrict(Map<String, Object> body) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/users/me/district',
        data: body,
      );
      return District.fromJson(response.data!);
    } on DioException catch (error) {
      throw LocationFailure.fromDio(error);
    }
  }

  Future<List<Map<String, dynamic>>> _getList(String path) async {
    try {
      final response = await _dio.get<List<dynamic>>(path);
      return response.data!.cast<Map<String, dynamic>>();
    } on DioException catch (error) {
      throw LocationFailure.fromDio(error);
    }
  }
}

final districtRepositoryProvider = Provider<DistrictRepository>((ref) {
  return DistrictRepository(ref.watch(dioProvider));
});
