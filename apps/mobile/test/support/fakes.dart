import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/auth/domain/auth_models.dart';
import 'package:mecraa/features/health/data/health_repository.dart';
import 'package:mecraa/features/health/domain/health_status.dart';
import 'package:mecraa/features/location/data/district_repository.dart';
import 'package:mecraa/features/location/data/location_service.dart';
import 'package:mecraa/features/location/domain/district.dart';

const kadikoy = District(
  id: 7,
  name: 'Kadıköy',
  provinceCode: 34,
  provinceName: 'İstanbul',
);

const uskudar = District(
  id: 8,
  name: 'Üsküdar',
  provinceCode: 34,
  provinceName: 'İstanbul',
);

const testUser = AuthUser(
  id: 'user-1',
  phone: '+905321234567',
  accountType: 'individual',
  district: kadikoy,
);

/// Freshly signed up: the district has not been determined yet.
const newUser = AuthUser(
  id: 'user-1',
  phone: '+905321234567',
  accountType: 'individual',
);

const newUserSession = StoredSession(
  tokens: AuthTokens(accessToken: 'access-1', refreshToken: 'refresh-1'),
  user: newUser,
);

const testSession = StoredSession(
  tokens: AuthTokens(accessToken: 'access-1', refreshToken: 'refresh-1'),
  user: testUser,
);

class InMemorySessionStore implements SessionStore {
  InMemorySessionStore([this.session]);

  StoredSession? session;

  @override
  Future<StoredSession?> read() async => session;

  @override
  Future<void> write(StoredSession session) async => this.session = session;

  @override
  Future<void> clear() async => session = null;
}

class FakeAuthRepository implements AuthRepository {
  Future<OtpChallenge> Function(String phone)? onRequestOtp;
  Future<StoredSession> Function(String phone, String code)? onVerifyOtp;
  Future<void> Function()? onLogout;

  final List<String> requestedPhones = [];
  final List<String> verifiedCodes = [];
  int logoutCalls = 0;

  @override
  Future<OtpChallenge> requestOtp(String phone) {
    requestedPhones.add(phone);
    return onRequestOtp?.call(phone) ??
        Future.value(OtpChallenge(phone: phone, resendInSeconds: 60));
  }

  @override
  Future<StoredSession> verifyOtp({
    required String phone,
    required String code,
  }) {
    verifiedCodes.add(code);
    return onVerifyOtp?.call(phone, code) ?? Future.value(testSession);
  }

  @override
  Future<void> logout() {
    logoutCalls++;
    return onLogout?.call() ?? Future.value();
  }
}

class FakeHealthRepository implements HealthRepository {
  FakeHealthRepository([this._fetch]);

  final Future<HealthStatus> Function()? _fetch;
  int calls = 0;

  @override
  Future<HealthStatus> fetch() {
    calls++;
    return _fetch?.call() ??
        Future.value(const HealthStatus(isOk: true, isDatabaseUp: true));
  }
}

class FakeLocationService implements LocationService {
  FakeLocationService([this.result = const LocationDenied()]);

  LocationResult result;
  Future<LocationResult> Function()? onCurrentPosition;

  /// The `askPermission` argument of every call, in order.
  final List<bool> askedPermission = [];
  int appSettingsOpened = 0;
  int locationSettingsOpened = 0;

  @override
  Future<LocationResult> currentPosition({required bool askPermission}) {
    askedPermission.add(askPermission);
    return onCurrentPosition?.call() ?? Future.value(result);
  }

  @override
  Future<void> openAppSettings() async => appSettingsOpened++;

  @override
  Future<void> openLocationSettings() async => locationSettingsOpened++;
}

class FakeDistrictRepository implements DistrictRepository {
  Future<District> Function(double latitude, double longitude)?
  onSetFromPosition;
  Future<List<Province>> Function()? onProvinces;
  Future<District> Function(int districtId)? onSetManually;

  final List<(double, double)> positions = [];
  final List<int> manualIds = [];

  @override
  Future<District> setFromPosition({
    required double latitude,
    required double longitude,
  }) {
    positions.add((latitude, longitude));
    return onSetFromPosition?.call(latitude, longitude) ??
        Future.value(kadikoy);
  }

  @override
  Future<District> setManually(int districtId) {
    manualIds.add(districtId);
    return onSetManually?.call(districtId) ??
        Future.value(districtId == uskudar.id ? uskudar : kadikoy);
  }

  @override
  Future<List<Province>> provinces() {
    return onProvinces?.call() ??
        Future.value(const [
          Province(code: 6, name: 'Ankara'),
          Province(code: 34, name: 'İstanbul'),
        ]);
  }

  @override
  Future<List<District>> districts(int provinceCode) {
    return Future.value(provinceCode == 34 ? const [kadikoy, uskudar] : []);
  }
}
