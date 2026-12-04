import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../engagement/presentation/post_store.dart';
import '../../posts/domain/post.dart';
import '../data/feed_repository.dart';

/// The part of a feed that has been loaded so far.
class FeedState {
  const FeedState({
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

/// Pages through a feed, newest first.
class FeedController extends AsyncNotifier<FeedState> {
  FeedController(this.kind);

  final FeedKind kind;

  @override
  Future<FeedState> build() async {
    final page = await ref.watch(feedRepositoryProvider).fetch(kind);
    _fresh(page.items);
    return FeedState(items: page.items, nextCursor: page.nextCursor);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(
      FeedState(
        items: current.items,
        nextCursor: current.nextCursor,
        loadingMore: true,
      ),
    );
    try {
      final page = await ref
          .read(feedRepositoryProvider)
          .fetch(kind, cursor: current.nextCursor);
      if (!ref.mounted) return;
      _fresh(page.items);
      final known = {for (final post in current.items) post.id};
      state = AsyncData(
        FeedState(
          items: [
            ...current.items,
            // A post that moved down a page while we were reading.
            ...page.items.where((post) => !known.contains(post.id)),
          ],
          nextCursor: page.nextCursor,
        ),
      );
    } on Object {
      if (!ref.mounted) return;
      state = AsyncData(
        FeedState(
          items: current.items,
          nextCursor: current.nextCursor,
          loadMoreFailed: true,
        ),
      );
    }
  }

  /// What just came from the API is newer than anything changed locally.
  void _fresh(List<Post> posts) {
    if (!ref.mounted) return;
    ref.read(postStoreProvider.notifier).forget(posts.map((post) => post.id));
  }
}

final feedProvider = AsyncNotifierProvider.autoDispose
    .family<FeedController, FeedState, FeedKind>(
      FeedController.new,
      retry: (retryCount, error) => null,
    );
