import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../../posts/domain/post.dart';
import '../../posts/domain/post_failure.dart';
import '../domain/comment.dart';

/// Likes, comments and shares of a post. Every method throws [PostFailure].
class EngagementRepository {
  const EngagementRepository(this._dio);

  final Dio _dio;

  static String _post(String id) => '/posts/${Uri.encodeComponent(id)}';

  /// Returns the post with its new counters.
  Future<Post> setLiked(String postId, {required bool liked}) async {
    try {
      final path = '${_post(postId)}/like';
      final response = liked
          ? await _dio.put<Map<String, dynamic>>(path)
          : await _dio.delete<Map<String, dynamic>>(path);
      return Post.fromJson(response.data!);
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// One page of comments, oldest first.
  Future<CommentPage> comments(String postId, {String? cursor}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '${_post(postId)}/comments',
        queryParameters: {'cursor': ?cursor},
      );
      return CommentPage.fromJson(response.data!);
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  Future<Comment> addComment(String postId, String text) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '${_post(postId)}/comments',
        data: {'text': text.trim()},
      );
      return Comment.fromJson(response.data!);
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  Future<void> removeComment(String postId, String commentId) async {
    try {
      await _dio.delete<void>(
        '${_post(postId)}/comments/${Uri.encodeComponent(commentId)}',
      );
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// Sends the post to connections. Returns the post with its new counters.
  Future<Post> share(String postId, List<String> recipientIds) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '${_post(postId)}/shares',
        data: {'recipientIds': recipientIds},
      );
      return Post.fromJson(response.data!);
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }
}

final engagementRepositoryProvider = Provider<EngagementRepository>((ref) {
  return EngagementRepository(ref.watch(dioProvider));
});
