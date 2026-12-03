import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/auth/domain/auth_models.dart';
import 'package:mecraa/features/health/data/health_repository.dart';
import 'package:mecraa/features/health/domain/health_status.dart';

const testUser = AuthUser(
  id: 'user-1',
  phone: '+905321234567',
  accountType: 'individual',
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
