import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository.dart';
import '../data/session_store.dart';
import '../domain/auth_models.dart';

/// The signed-in user, or null when signed out. Loading only while the
/// stored session is read at startup.
class SessionController extends AsyncNotifier<AuthUser?> {
  @override
  Future<AuthUser?> build() async {
    return (await ref.watch(sessionStoreProvider).read())?.user;
  }

  Future<void> signIn(StoredSession session) async {
    await ref.read(sessionStoreProvider).write(session);
    state = AsyncData(session.user);
  }

  /// Signs out on this device. The server-side session is closed on a
  /// best-effort basis: if the API cannot be reached the user is still
  /// signed out locally and the server session lapses on its own.
  Future<void> signOut() async {
    try {
      await ref.read(authRepositoryProvider).logout();
    } on Object {
      // Ignored on purpose, see above.
    }
    await expire();
  }

  /// Drops the local session, e.g. after the API rejected the refresh token.
  Future<void> expire() async {
    await ref.read(sessionStoreProvider).clear();
    state = const AsyncData(null);
  }
}

final sessionControllerProvider =
    AsyncNotifierProvider<SessionController, AuthUser?>(
      SessionController.new,
      retry: (retryCount, error) => null,
    );
