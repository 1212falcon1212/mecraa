import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/post_repository.dart';
import '../domain/post.dart';

/// The posts of one user that have been loaded so far.
class UserPostsState {
  const UserPostsState({
    required this.items,
    this.nextCursor,
    this.loadingMore = false,
    this.loadMoreFailed = false,
  });

  final List<Post> items;

  /// Null when everything has been loaded.
  final String? nextCursor;
  final bool loadingMore;
  final bool loadMoreFailed;

  bool get hasMore => nextCursor != null;
}

/// Pages through a user's posts, newest first.
class UserPostsController extends AsyncNotifier<UserPostsState> {
  UserPostsController(this.username);

  final String username;

  @override
  Future<UserPostsState> build() async {
    final page = await ref.watch(postRepositoryProvider).fetchByUser(username);
    return UserPostsState(items: page.items, nextCursor: page.nextCursor);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(
      UserPostsState(
        items: current.items,
        nextCursor: current.nextCursor,
        loadingMore: true,
      ),
    );
    try {
      final page = await ref
          .read(postRepositoryProvider)
          .fetchByUser(username, cursor: current.nextCursor);
      if (!ref.mounted) return;
      state = AsyncData(
        UserPostsState(
          items: [...current.items, ...page.items],
          nextCursor: page.nextCursor,
        ),
      );
    } on Object {
      if (!ref.mounted) return;
      state = AsyncData(
        UserPostsState(
          items: current.items,
          nextCursor: current.nextCursor,
          loadMoreFailed: true,
        ),
      );
    }
  }
}

final userPostsProvider = AsyncNotifierProvider.autoDispose
    .family<UserPostsController, UserPostsState, String>(
      UserPostsController.new,
      retry: (retryCount, error) => null,
    );

/// A single post by id.
final postProvider = FutureProvider.autoDispose.family<Post, String>((ref, id) {
  return ref.watch(postRepositoryProvider).fetch(id);
}, retry: (retryCount, error) => null);

/// Places in the user's district matching a query ('' lists them all).
final placeSearchProvider = FutureProvider.autoDispose
    .family<List<Place>, String>((ref, query) {
      return ref.watch(postRepositoryProvider).searchPlaces(query);
    }, retry: (retryCount, error) => null);

/// Pages through the posts shared at one place, newest first.
class PlacePostsController extends AsyncNotifier<UserPostsState> {
  PlacePostsController(this.placeId);

  final String placeId;

  @override
  Future<UserPostsState> build() async {
    final page = await ref.watch(postRepositoryProvider).fetchByPlace(placeId);
    return UserPostsState(items: page.items, nextCursor: page.nextCursor);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(
      UserPostsState(
        items: current.items,
        nextCursor: current.nextCursor,
        loadingMore: true,
      ),
    );
    try {
      final page = await ref
          .read(postRepositoryProvider)
          .fetchByPlace(placeId, cursor: current.nextCursor);
      if (!ref.mounted) return;
      state = AsyncData(
        UserPostsState(
          items: [...current.items, ...page.items],
          nextCursor: page.nextCursor,
        ),
      );
    } on Object {
      if (!ref.mounted) return;
      state = AsyncData(
        UserPostsState(
          items: current.items,
          nextCursor: current.nextCursor,
          loadMoreFailed: true,
        ),
      );
    }
  }
}

final placePostsProvider = AsyncNotifierProvider.autoDispose
    .family<PlacePostsController, UserPostsState, String>(
      PlacePostsController.new,
      retry: (retryCount, error) => null,
    );

/// A place with its district and post counter.
final placeProvider = FutureProvider.autoDispose.family<PlaceDetail, String>((
  ref,
  id,
) {
  return ref.watch(postRepositoryProvider).fetchPlace(id);
}, retry: (retryCount, error) => null);
