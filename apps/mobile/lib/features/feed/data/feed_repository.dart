import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../../posts/domain/post.dart';
import '../../posts/domain/post_failure.dart';

/// The two feeds of the home screen.
enum FeedKind {
  /// Kent Duvarı: public posts of the user's district.
  city,

  /// Posts of the user's connections.
  network,
}

class FeedRepository {
  const FeedRepository(this._dio);

  final Dio _dio;

  /// One page of a feed, newest first. Throws [PostFailure].
  Future<PostPage> fetch(FeedKind kind, {String? cursor}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/feed/${kind.name}',
        queryParameters: {'cursor': ?cursor},
      );
      return PostPage.fromJson(response.data!);
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }
}

final feedRepositoryProvider = Provider<FeedRepository>((ref) {
  return FeedRepository(ref.watch(dioProvider));
});
