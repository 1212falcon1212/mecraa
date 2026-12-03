import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/auth_models.dart';

/// Persists the session (tokens and the signed-in user) on the device.
abstract class SessionStore {
  Future<StoredSession?> read();
  Future<void> write(StoredSession session);
  Future<void> clear();
}

/// Keeps the session in the Keychain (iOS) or Keystore-backed storage
/// (Android), with an in-memory copy so requests do not hit the platform
/// channel every time.
class SecureSessionStore implements SessionStore {
  SecureSessionStore([this._storage = const FlutterSecureStorage()]);

  static const String _key = 'mecraa.session';

  final FlutterSecureStorage _storage;
  StoredSession? _cached;
  bool _loaded = false;

  @override
  Future<StoredSession?> read() async {
    if (_loaded) return _cached;

    final raw = await _storage.read(key: _key);
    if (raw != null) {
      try {
        _cached = StoredSession.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      } on Object {
        // Unreadable data (e.g. an older format): treat as signed out.
        await _storage.delete(key: _key);
      }
    }
    _loaded = true;
    return _cached;
  }

  @override
  Future<void> write(StoredSession session) async {
    await _storage.write(key: _key, value: jsonEncode(session.toJson()));
    _cached = session;
    _loaded = true;
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _key);
    _cached = null;
    _loaded = true;
  }
}

final sessionStoreProvider = Provider<SessionStore>(
  (ref) => SecureSessionStore(),
);
