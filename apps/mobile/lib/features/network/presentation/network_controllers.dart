import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profile/presentation/my_profile_controller.dart';

import '../data/network_repository.dart';
import '../domain/connection.dart';

/// How the signed-in user stands to the user with this id.
final connectionStateProvider = FutureProvider.autoDispose
    .family<ConnectionStanding, String>((ref, userId) {
      return ref.watch(networkRepositoryProvider).state(userId);
    }, retry: (retryCount, error) => null);

/// Connection requests waiting for an answer.
final incomingRequestsProvider =
    FutureProvider.autoDispose<List<IncomingRequest>>((ref) {
      return ref.watch(networkRepositoryProvider).incoming();
    }, retry: (retryCount, error) => null);

/// The people the signed-in user is connected to.
final connectionsProvider = FutureProvider.autoDispose<List<NetworkUser>>((
  ref,
) {
  return ref.watch(networkRepositoryProvider).connections();
}, retry: (retryCount, error) => null);

/// What a connection list shows.
class ConnectionListState {
  const ConnectionListState({
    required this.items,
    this.nextCursor,
    this.loadingMore = false,
  });

  final List<NetworkUser> items;
  final String? nextCursor;
  final bool loadingMore;

  bool get hasMore => nextCursor != null;
}

/// The connections of one user, a page at a time.
class ConnectionListController extends AsyncNotifier<ConnectionListState> {
  ConnectionListController(this.userId);

  final String userId;

  @override
  Future<ConnectionListState> build() async {
    final page = await ref
        .watch(networkRepositoryProvider)
        .connectionsOf(userId);
    return ConnectionListState(items: page.items, nextCursor: page.nextCursor);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(
      ConnectionListState(
        items: current.items,
        nextCursor: current.nextCursor,
        loadingMore: true,
      ),
    );
    try {
      final page = await ref
          .read(networkRepositoryProvider)
          .connectionsOf(userId, cursor: current.nextCursor);
      if (!ref.mounted) return;
      final latest = state.value ?? current;
      state = AsyncData(
        ConnectionListState(
          items: [...latest.items, ...page.items],
          nextCursor: page.nextCursor,
        ),
      );
    } on NetworkFailure {
      if (ref.mounted) {
        final latest = state.value ?? current;
        state = AsyncData(
          ConnectionListState(
            items: latest.items,
            nextCursor: latest.nextCursor,
          ),
        );
      }
    }
  }

  /// Ends the signed-in user's connection with [otherId] and takes them
  /// out of the list. Throws [NetworkFailure].
  Future<void> remove(String otherId) async {
    await ref.read(networkRepositoryProvider).disconnect(otherId);
    if (!ref.mounted) return;
    final current = state.value;
    if (current != null) {
      state = AsyncData(
        ConnectionListState(
          items: [
            for (final item in current.items)
              if (item.id != otherId) item,
          ],
          nextCursor: current.nextCursor,
          loadingMore: current.loadingMore,
        ),
      );
    }
    // The counter on the profile, the share list and the button on their
    // profile all follow.
    ref.invalidate(myProfileProvider);
    ref.invalidate(connectionsProvider);
    ref.invalidate(connectionStateProvider(otherId));
  }
}

final connectionListProvider = AsyncNotifierProvider.autoDispose
    .family<ConnectionListController, ConnectionListState, String>(
      ConnectionListController.new,
      retry: (retryCount, error) => null,
    );
