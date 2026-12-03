import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/features/auth/domain/auth_models.dart';
import 'package:mecraa/features/location/domain/district.dart';
import 'package:mecraa/features/location/domain/location_failure.dart';

import '../../support/fakes.dart';

DioException _error({int? status, Object? body}) {
  final options = RequestOptions(path: '/users/me/district');
  return DioException(
    requestOptions: options,
    response: status == null
        ? null
        : Response(requestOptions: options, statusCode: status, data: body),
  );
}

void main() {
  test('District survives a JSON round trip', () {
    final copy = District.fromJson(kadikoy.toJson());

    expect(copy.id, 7);
    expect(copy.name, 'Kadıköy');
    expect(copy.provinceCode, 34);
    expect(copy.provinceName, 'İstanbul');
  });

  group('AuthUser.district', () {
    test('is kept when the session is stored and read back', () {
      final copy = StoredSession.fromJson(testSession.toJson());

      expect(copy.user.district?.name, 'Kadıköy');
    });

    test('is null for a user without a district', () {
      final copy = StoredSession.fromJson(newUserSession.toJson());

      expect(copy.user.district, isNull);
    });

    test('is null for a session stored before districts existed', () {
      final user = AuthUser.fromJson(const {
        'id': 'user-1',
        'phone': '+905321234567',
        'accountType': 'individual',
      });

      expect(user.district, isNull);
    });
  });

  group('LocationFailure.fromDio', () {
    test('recognises a position outside every district', () {
      final failure = LocationFailure.fromDio(
        _error(status: 422, body: {'code': 'location_unsupported'}),
      );

      expect(failure.code, LocationFailureCode.unsupported);
    });

    test('treats a missing response as a network problem', () {
      expect(
        LocationFailure.fromDio(_error()).code,
        LocationFailureCode.network,
      );
    });

    test('falls back to unknown for other errors', () {
      expect(
        LocationFailure.fromDio(_error(status: 500, body: 'oops')).code,
        LocationFailureCode.unknown,
      );
      expect(
        LocationFailure.fromDio(
          _error(status: 404, body: {'code': 'district_not_found'}),
        ).code,
        LocationFailureCode.unknown,
      );
    });
  });
}
