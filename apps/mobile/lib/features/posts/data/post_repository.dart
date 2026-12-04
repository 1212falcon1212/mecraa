import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/media/photo_picker.dart';
import '../../../core/network/dio_provider.dart';
import '../domain/post.dart';
import '../domain/post_failure.dart';

class PostRepository {
  const PostRepository(this._dio);

  final Dio _dio;

  /// Large uploads on a mobile connection need longer than the default.
  static const Duration _uploadTimeout = Duration(seconds: 60);

  /// Uploads [photo] and returns the id to create a post with. Throws
  /// [PostFailure].
  Future<String> uploadPhoto(PickedPhoto photo) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/media/photos',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(photo.bytes, filename: photo.name),
        }),
        options: Options(
          sendTimeout: _uploadTimeout,
          receiveTimeout: _uploadTimeout,
        ),
      );
      return response.data!['id'] as String;
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// Creates the post described by [draft]. [mediaId] is the uploaded photo
  /// of a photo post. Throws [PostFailure].
  Future<Post> create(PostDraft draft, {String? mediaId}) async {
    final place = draft.place;
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/posts',
        data: {
          'type': draft.type.name,
          if (draft.text.trim().isNotEmpty) 'text': draft.text.trim(),
          'mediaId': ?mediaId,
          if (place is ExistingPlace) 'placeId': place.place.id,
          if (place is NewPlace) 'placeName': place.name,
          'visibility': draft.visibility.name,
          'commentsEnabled': draft.commentsEnabled,
        },
      );
      return Post.fromJson(response.data!);
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// Throws [PostFailure]; `notFound` when the post is hidden or gone.
  Future<Post> fetch(String id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/posts/${Uri.encodeComponent(id)}',
      );
      return Post.fromJson(response.data!);
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// One page of a user's posts, newest first. Throws [PostFailure].
  Future<PostPage> fetchByUser(String username, {String? cursor}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/users/by-username/${Uri.encodeComponent(username)}/posts',
        queryParameters: {'cursor': ?cursor},
      );
      return PostPage.fromJson(response.data!);
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// Places of the signed-in user's district matching [query]. Throws
  /// [PostFailure].
  Future<List<Place>> searchPlaces(String query) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        '/places',
        queryParameters: {if (query.isNotEmpty) 'query': query},
      );
      return [
        for (final item in response.data!)
          Place.fromJson(item as Map<String, dynamic>),
      ];
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }
}

final postRepositoryProvider = Provider<PostRepository>((ref) {
  return PostRepository(ref.watch(dioProvider));
});
