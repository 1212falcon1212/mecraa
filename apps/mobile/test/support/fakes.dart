import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/auth/domain/auth_models.dart';
import 'package:mecraa/features/health/data/health_repository.dart';
import 'package:mecraa/features/health/domain/health_status.dart';
import 'package:mecraa/features/location/data/district_repository.dart';
import 'package:mecraa/features/location/data/location_service.dart';
import 'package:mecraa/features/location/domain/district.dart';
import 'package:mecraa/features/profile/data/profile_repository.dart';
import 'package:mecraa/features/profile/domain/profile.dart';
import 'package:mecraa/features/profile/domain/profile_failure.dart';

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
  username: 'sahin.k',
  displayName: 'Şahin Kaya',
  bio: 'Kadıköy sokaklarında.',
  district: kadikoy,
);

/// Another user, as the public profile endpoint returns them.
const defne = PublicProfile(
  id: 'user-2',
  username: 'defne.kaya',
  displayName: 'Defne Kaya',
  bio: 'Ege sabahları ve sakin rotalar.',
  district: uskudar,
  stats: ProfileStats(engagementScore: 960, postCount: 68, networkCount: 12400),
);

/// Has a district but has not set up a profile yet.
const profilelessUser = AuthUser(
  id: 'user-1',
  phone: '+905321234567',
  accountType: 'individual',
  district: kadikoy,
);

const profilelessSession = StoredSession(
  tokens: AuthTokens(accessToken: 'access-1', refreshToken: 'refresh-1'),
  user: profilelessUser,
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

/// Behaves like the API for the user held in [store]: reads return that
/// user, and updates are applied to a copy of it.
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository(this.store);

  final InMemorySessionStore store;

  ProfileStats stats = ProfileStats.zero;
  Future<MyProfile> Function()? onFetchMine;
  Future<UsernameStatus> Function(String username)? onCheckUsername;

  /// Thrown by the next [update] calls when set.
  Object? updateError;

  /// Public profiles by username; other names are not found.
  final Map<String, PublicProfile> others = {defne.username: defne};
  Future<PublicProfile> Function(String username)? onFetchByUsername;
  final List<String> fetchedUsernames = [];

  int fetchCalls = 0;
  final List<String> checkedUsernames = [];
  final List<({String? username, String? displayName, String? bio})> updates =
      [];

  @override
  Future<MyProfile> fetchMine() {
    fetchCalls++;
    return onFetchMine?.call() ??
        Future.value(MyProfile(user: store.session!.user, stats: stats));
  }

  @override
  Future<PublicProfile> fetchByUsername(String username) async {
    fetchedUsernames.add(username);
    if (onFetchByUsername case final fetch?) return fetch(username);
    final profile = others[username];
    if (profile == null) {
      throw const ProfileFailure(ProfileFailureCode.userNotFound);
    }
    return profile;
  }

  @override
  Future<MyProfile> update({
    String? username,
    String? displayName,
    String? bio,
  }) async {
    updates.add((username: username, displayName: displayName, bio: bio));
    if (updateError case final error?) throw error;
    final user = store.session!.user;
    return MyProfile(
      user: AuthUser(
        id: user.id,
        phone: user.phone,
        accountType: user.accountType,
        username: username ?? user.username,
        displayName: displayName ?? user.displayName,
        bio: bio == null ? user.bio : (bio.isEmpty ? null : bio),
        district: user.district,
      ),
      stats: stats,
    );
  }

  @override
  Future<UsernameStatus> checkUsername(String username) {
    checkedUsernames.add(username);
    return onCheckUsername?.call(username) ??
        Future.value(UsernameStatus.available);
  }
}
