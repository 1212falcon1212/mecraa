import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/media/photo_picker.dart';
import '../../../core/media/video_picker.dart';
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

  /// Videos are large and the API reads the whole file before it answers.
  static const Duration _videoUploadTimeout = Duration(minutes: 5);
  static const Duration _videoPollInterval = Duration(milliseconds: 1500);
  static const Duration _videoProcessingLimit = Duration(minutes: 3);

  /// Uploads [video] and returns the id of the media, which the API is now
  /// processing; see [waitForVideo]. [onProgress] gets the uploaded fraction.
  /// Throws [PostFailure].
  Future<String> uploadVideo(
    PickedVideo video, {
    void Function(double fraction)? onProgress,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/media/videos',
        data: FormData.fromMap({
          'file': await MultipartFile.fromFile(
            video.path,
            filename: video.name,
          ),
        }),
        options: Options(
          sendTimeout: _videoUploadTimeout,
          receiveTimeout: _videoUploadTimeout,
        ),
        onSendProgress: (sent, total) {
          if (total > 0) onProgress?.call(sent / total);
        },
      );
      return response.data!['id'] as String;
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// Completes when the uploaded video can be posted. Throws [PostFailure]
  /// with `videoFailed` when the API could not process it in time.
  Future<void> waitForVideo(String mediaId) async {
    final deadline = DateTime.now().add(_videoProcessingLimit);
    while (true) {
      final String status;
      try {
        final response = await _dio.get<Map<String, dynamic>>(
          '/media/${Uri.encodeComponent(mediaId)}',
        );
        status = response.data!['status'] as String;
      } on DioException catch (error) {
        throw PostFailure.fromDio(error);
      }
      if (status == 'ready') return;
      if (status == 'failed' || DateTime.now().isAfter(deadline)) {
        throw const PostFailure(PostFailureCode.videoFailed);
      }
      await Future<void>.delayed(_videoPollInterval);
    }
  }

  /// Creates the post described by [draft]. [mediaId] is the uploaded photo
  /// or video the post carries. Throws [PostFailure].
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

  /// A place with its district and post counter. Throws [PostFailure].
  Future<PlaceDetail> fetchPlace(String id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/places/${Uri.encodeComponent(id)}',
      );
      return PlaceDetail.fromJson(response.data!);
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// One page of the posts shared at a place the viewer may see, newest
  /// first. Throws [PostFailure].
  Future<PostPage> fetchByPlace(String placeId, {String? cursor}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/places/${Uri.encodeComponent(placeId)}/posts',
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
