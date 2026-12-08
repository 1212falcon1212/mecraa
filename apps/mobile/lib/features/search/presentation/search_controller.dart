import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/search_repository.dart';
import '../domain/search.dart';

class SearchState {
  const SearchState({
    this.query = '',
    this.kind = SearchKind.all,
    this.results,
    this.loadingMore = false,
    this.loadMoreFailed = false,
  });

  /// What is being searched for, trimmed. Empty means nothing yet.
  final String query;
  final SearchKind kind;

  /// Null while there is nothing to search for.
  final AsyncValue<SearchResults>? results;
  final bool loadingMore;
  final bool loadMoreFailed;
}

/// Searches as the user types, a moment after they stop, and pages through
/// one kind of result.
class SearchQueryController extends Notifier<SearchState> {
  /// How long typing has to rest before a search goes out.
  static const Duration debounce = Duration(milliseconds: 350);

  /// The API takes no longer queries.
  static const int maxQueryLength = 80;

  Timer? _timer;

  /// Grows with every new search, so a late answer to an old one is dropped.
  int _generation = 0;

  @override
  SearchState build() {
    ref.onDispose(() => _timer?.cancel());
    return const SearchState();
  }

  void setQuery(String text) {
    final query = text.trim();
    if (query == state.query) return;
    _timer?.cancel();
    _generation++;
    if (query.isEmpty) {
      state = SearchState(kind: state.kind);
      return;
    }
    state = SearchState(
      query: query,
      kind: state.kind,
      results: const AsyncLoading(),
    );
    _timer = Timer(debounce, _run);
  }

  void setKind(SearchKind kind) {
    if (kind == state.kind) return;
    _timer?.cancel();
    _generation++;
    if (state.query.isEmpty) {
      state = SearchState(kind: kind);
      return;
    }
    state = SearchState(
      query: state.query,
      kind: kind,
      results: const AsyncLoading(),
    );
    _run();
  }

  /// Runs the current search again, after it failed.
  void retry() {
    if (state.query.isEmpty) return;
    _timer?.cancel();
    _generation++;
    state = SearchState(
      query: state.query,
      kind: state.kind,
      results: const AsyncLoading(),
    );
    _run();
  }

  Future<void> _run() async {
    final generation = _generation;
    final query = state.query;
    final kind = state.kind;
    AsyncValue<SearchResults> results;
    try {
      results = AsyncData(
        await ref.read(searchRepositoryProvider).search(query, kind: kind),
      );
    } on Object catch (error, stack) {
      results = AsyncError(error, stack);
    }
    if (!ref.mounted || generation != _generation) return;
    state = SearchState(query: query, kind: kind, results: results);
  }

  /// The next page of the kind on screen.
  Future<void> loadMore() async {
    final current = state;
    final results = current.results?.value;
    final kind = current.kind;
    if (results == null || kind == SearchKind.all || current.loadingMore) {
      return;
    }
    final cursor = switch (kind) {
      SearchKind.people => results.people?.nextCursor,
      SearchKind.places => results.places?.nextCursor,
      SearchKind.posts => results.posts?.nextCursor,
      SearchKind.all => null,
    };
    if (cursor == null) return;

    final generation = _generation;
    state = SearchState(
      query: current.query,
      kind: kind,
      results: current.results,
      loadingMore: true,
    );
    try {
      final next = await ref
          .read(searchRepositoryProvider)
          .search(current.query, kind: kind, cursor: cursor);
      if (!ref.mounted || generation != _generation) return;
      state = SearchState(
        query: current.query,
        kind: kind,
        results: AsyncData(results.followedBy(next)),
      );
    } on Object {
      if (!ref.mounted || generation != _generation) return;
      state = SearchState(
        query: current.query,
        kind: kind,
        results: current.results,
        loadMoreFailed: true,
      );
    }
  }
}

final searchControllerProvider =
    NotifierProvider.autoDispose<SearchQueryController, SearchState>(
      SearchQueryController.new,
    );
