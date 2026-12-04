import 'package:flutter_riverpod/flutter_riverpod.dart';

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
