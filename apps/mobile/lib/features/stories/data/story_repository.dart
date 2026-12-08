import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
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
