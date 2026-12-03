import 'package:dio/dio.dart';

enum LocationFailureCode {
  /// The position is not inside (or close to) any supported district.
  unsupported,
  network,
  unknown,
}

/// A district request that did not succeed, in a form the UI can explain.
class LocationFailure implements Exception {
  const LocationFailure(this.code);

  /// Maps an API error (see `geo.errors.ts` on the backend) or a transport
  /// error to a failure.
  factory LocationFailure.fromDio(DioException error) {
    final body = error.response?.data;
    if (body is Map && body['code'] == 'location_unsupported') {
      return const LocationFailure(LocationFailureCode.unsupported);
    }
    return LocationFailure(
      error.response == null
          ? LocationFailureCode.network
          : LocationFailureCode.unknown,
    );
  }

  final LocationFailureCode code;

  @override
  String toString() => 'LocationFailure(${code.name})';
}
