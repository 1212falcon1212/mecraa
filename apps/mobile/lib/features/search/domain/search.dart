import 'package:dio/dio.dart';

import '../../network/domain/connection.dart';
import '../../posts/domain/post.dart';

/// What a search looks for: a few of everything, or one kind in pages.
enum SearchKind { all, people, places, posts }

/// The results of one kind.
class SearchGroup<T> {
  const SearchGroup({required this.items, this.total = 0, this.nextCursor});

  static SearchGroup<T>? fromJson<T>(
    Object? json,
    T Function(Map<String, dynamic>) item,
  ) {
    if (json is! Map<String, dynamic>) return null;
    return SearchGroup<T>(
      items: [
        for (final entry in json['items'] as List<dynamic>)
          item(entry as Map<String, dynamic>),
      ],
      total: (json['total'] as num?)?.toInt() ?? 0,
      nextCursor: json['nextCursor'] as String?,
    );
  }

  final List<T> items;

  /// The search engine's estimate of everything that matches.
  final int total;
  final String? nextCursor;

  bool get hasMore => nextCursor != null;

  /// Never less than what is on screen.
  int get count => total < items.length ? items.length : total;

  /// This page followed by [next].
  SearchGroup<T> followedBy(SearchGroup<T> next) {
    return SearchGroup<T>(
      items: [...items, ...next.items],
      total: next.total,
      nextCursor: next.nextCursor,
    );
  }
}

/// What a search found. Kinds that were not asked for are null.
class SearchResults {
  const SearchResults({this.people, this.places, this.posts});

  factory SearchResults.fromJson(Map<String, dynamic> json) {
    return SearchResults(
      people: SearchGroup.fromJson(json['people'], NetworkUser.fromJson),
      places: SearchGroup.fromJson(json['places'], PlaceDetail.fromJson),
      posts: SearchGroup.fromJson(json['posts'], Post.fromJson),
    );
  }

  final SearchGroup<NetworkUser>? people;
  final SearchGroup<PlaceDetail>? places;
  final SearchGroup<Post>? posts;

  bool get isEmpty =>
      (people?.items.isEmpty ?? true) &&
      (places?.items.isEmpty ?? true) &&
      (posts?.items.isEmpty ?? true);

  /// These results with the next page of whichever kind [next] holds.
  SearchResults followedBy(SearchResults next) {
    return SearchResults(
      people: _join(people, next.people),
      places: _join(places, next.places),
      posts: _join(posts, next.posts),
    );
  }

  static SearchGroup<T>? _join<T>(SearchGroup<T>? a, SearchGroup<T>? b) {
    if (a == null || b == null) return a ?? b;
    return a.followedBy(b);
  }
}

enum SearchFailureCode {
  districtRequired,

  /// The search engine cannot be reached; nothing is wrong with the query.
  unavailable,
  invalid,
  network,
  unknown,
}

/// A search that did not succeed, in a form the UI can explain.
class SearchFailure implements Exception {
  const SearchFailure(this.code);

  /// Maps an API error (see `search.errors.ts` on the backend) or a
  /// transport error to a failure.
  factory SearchFailure.fromDio(DioException error) {
    final response = error.response;
    if (response == null) return const SearchFailure(SearchFailureCode.network);
    final body = response.data;
    final code = body is Map ? body['code'] : null;
    return SearchFailure(switch (code) {
      'district_required' => SearchFailureCode.districtRequired,
      'search_unavailable' => SearchFailureCode.unavailable,
      'search_input_invalid' => SearchFailureCode.invalid,
      _ when response.statusCode == 400 => SearchFailureCode.invalid,
      _ => SearchFailureCode.unknown,
    });
  }

  final SearchFailureCode code;

  @override
  String toString() => 'SearchFailure(${code.name})';
}
