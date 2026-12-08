import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../domain/search.dart';

class SearchRepository {
  const SearchRepository(this._dio);

  final Dio _dio;

  /// Searches the signed-in user's district. [SearchKind.all] returns a few
  /// of each kind; one kind comes in pages, continued with [cursor]. Throws
  /// [SearchFailure].
  Future<SearchResults> search(
    String query, {
    SearchKind kind = SearchKind.all,
    String? cursor,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/search',
        queryParameters: {'q': query, 'type': kind.name, 'cursor': ?cursor},
      );
      return SearchResults.fromJson(response.data!);
    } on DioException catch (error) {
      throw SearchFailure.fromDio(error);
    }
  }
}

final searchRepositoryProvider = Provider<SearchRepository>((ref) {
  return SearchRepository(ref.watch(dioProvider));
});
