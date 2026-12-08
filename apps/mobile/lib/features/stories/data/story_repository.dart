import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../../messaging/domain/conversation.dart';
import '../../posts/domain/post.dart';
import '../../posts/domain/post_failure.dart';
import '../domain/story.dart';

/// Stories share their uploads, places and error codes with posts, so the
/// failures are [PostFailure]s too.
class StoryRepository {
  const StoryRepository(this._dio);

  final Dio _dio;

  /// The stories of the home rail. Throws [PostFailure].
  Future<StoryRail> rail() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/stories/rail');
      return StoryRail.fromJson(response.data!);
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// Shares the story described by [draft], whose photo or video was
  /// uploaded as [mediaId]. Throws [PostFailure].
  Future<Story> create(StoryDraft draft, {required String mediaId}) async {
    final place = draft.place;
    final caption = draft.caption.trim();
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/stories',
        data: {
          'type': draft.video == null ? 'photo' : 'video',
          'mediaId': mediaId,
          if (caption.isNotEmpty) 'caption': caption,
          if (place is ExistingPlace) 'placeId': place.place.id,
          if (place is NewPlace) 'placeName': place.name,
          'visibility': draft.visibility.name,
        },
      );
      return Story.fromJson(response.data!);
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// Tells the API that the signed-in user watched the story. Throws
  /// [PostFailure]; `notFound` when the story has ended meanwhile.
  Future<void> markSeen(String id) async {
    try {
      await _dio.post<void>('/stories/${Uri.encodeComponent(id)}/view');
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// A running story the user may see. Throws [PostFailure]; `notFound`
  /// when it has ended, was deleted or is hidden.
  Future<Story> fetch(String id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/stories/${Uri.encodeComponent(id)}',
      );
      return Story.fromJson(response.data!);
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// Who watched one of the user's own stories. Throws [PostFailure].
  Future<StoryViewerPage> viewers(String id, {String? cursor}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/stories/${Uri.encodeComponent(id)}/viewers',
        queryParameters: {'cursor': ?cursor},
      );
      return StoryViewerPage.fromJson(response.data!);
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// Answers a story with [text], or with a heart when there is none. The
  /// answer is a message to the author, so this throws [MessagingFailure];
  /// `notFound` when the story has ended meanwhile.
  Future<void> reply(String id, {String? text}) async {
    try {
      await _dio.post<void>(
        '/stories/${Uri.encodeComponent(id)}/replies',
        data: text == null ? {'reaction': 'heart'} : {'text': text},
      );
    } on DioException catch (error) {
      throw MessagingFailure.fromDio(error);
    }
  }

  /// The running stories of [username] that the signed-in user may see,
  /// oldest first. Throws [PostFailure].
  Future<List<Story>> byUser(String username) async {
    try {
      final response = await _dio.get<List<dynamic>>(
        '/users/by-username/${Uri.encodeComponent(username)}/stories',
      );
      return [
        for (final item in response.data!)
          Story.fromJson(item as Map<String, dynamic>),
      ];
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// The signed-in user's archive. Throws [PostFailure].
  Future<StoryArchive> archive() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/stories/archive');
      return StoryArchive.fromJson(response.data!);
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// Keeps one of the user's own stories past its 24 hours. When the
  /// archive is full the API drops the oldest. Throws [PostFailure].
  Future<void> addToArchive(String id) async {
    try {
      await _dio.put<void>('/stories/${Uri.encodeComponent(id)}/archive');
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// Takes a story out of the archive. One that has ended is deleted for
  /// good by this. Throws [PostFailure].
  Future<void> removeFromArchive(String id) async {
    try {
      await _dio.delete<void>('/stories/${Uri.encodeComponent(id)}/archive');
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }

  /// Deletes one of the signed-in user's stories. Throws [PostFailure].
  Future<void> delete(String id) async {
    try {
      await _dio.delete<void>('/stories/${Uri.encodeComponent(id)}');
    } on DioException catch (error) {
      throw PostFailure.fromDio(error);
    }
  }
}

final storyRepositoryProvider = Provider<StoryRepository>((ref) {
  return StoryRepository(ref.watch(dioProvider));
});
