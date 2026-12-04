import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../domain/conversation.dart';

/// Conversations and their messages. Every method throws
/// [MessagingFailure].
class MessagingRepository {
  const MessagingRepository(this._dio);

  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (error) {
      throw MessagingFailure.fromDio(error);
    }
  }

  static String _id(String id) => Uri.encodeComponent(id);

  /// The conversations that have something in them, latest first.
  Future<List<Conversation>> inbox() => _guard(() async {
    final response = await _dio.get<List<dynamic>>('/conversations');
    return [
      for (final item in response.data!)
        Conversation.fromJson(item as Map<String, dynamic>),
    ];
  });

  /// Threads strangers started, waiting for the user's decision.
  Future<List<Conversation>> requests() => _guard(() async {
    final response = await _dio.get<List<dynamic>>(
      '/conversations',
      queryParameters: {'box': 'requests'},
    );
    return [
      for (final item in response.data!)
        Conversation.fromJson(item as Map<String, dynamic>),
    ];
  });

  /// Moves a request to the message list.
  Future<void> accept(String conversationId) => _guard(
    () => _dio.post<void>('/conversations/${_id(conversationId)}/accept'),
  );

  /// Sends an uploaded photo or video.
  Future<ChatMessage> sendMedia(
    String conversationId,
    String mediaId, {
    bool viewOnce = false,
  }) => _guard(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/conversations/${_id(conversationId)}/messages',
      data: {'mediaId': mediaId, if (viewOnce) 'viewOnce': true},
    );
    return ChatMessage.fromJson(response.data!);
  });

  /// The file of a view-once message. The server hands it out a single
  /// time; a second call throws `alreadyOpened`.
  Future<Uint8List> openOnce(String conversationId, String messageId) => _guard(
    () async {
      final response = await _dio.post<List<int>>(
        '/conversations/${_id(conversationId)}/messages/${_id(messageId)}/open',
        options: Options(
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(minutes: 2),
        ),
      );
      return Uint8List.fromList(response.data!);
    },
  );

  /// The user's presence setting and their connections who are online.
  Future<Presence> presence() => _guard(() async {
    final response = await _dio.get<Map<String, dynamic>>('/presence');
    return Presence.fromJson(response.data!);
  });

  /// Shows or hides the user's own presence.
  Future<Presence> setPresenceVisible(bool visible) => _guard(() async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/presence',
      data: {'visible': visible},
    );
    return Presence.fromJson(response.data!);
  });

  /// The thread with [userId], created when there is none yet.
  Future<Conversation> open(String userId) => _guard(() async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/conversations',
      data: {'userId': userId},
    );
    return Conversation.fromJson(response.data!);
  });

  Future<ChatPage> messages(String conversationId, {String? cursor}) =>
      _guard(() async {
        final response = await _dio.get<Map<String, dynamic>>(
          '/conversations/${_id(conversationId)}/messages',
          queryParameters: {'cursor': ?cursor},
        );
        return ChatPage.fromJson(response.data!);
      });

  Future<ChatMessage> send(String conversationId, String text) =>
      _guard(() async {
        final response = await _dio.post<Map<String, dynamic>>(
          '/conversations/${_id(conversationId)}/messages',
          data: {'text': text},
        );
        return ChatMessage.fromJson(response.data!);
      });

  Future<void> markRead(String conversationId) => _guard(
    () => _dio.post<void>('/conversations/${_id(conversationId)}/read'),
  );

  /// Deletes the thread for the signed-in user only.
  Future<void> clear(String conversationId) =>
      _guard(() => _dio.delete<void>('/conversations/${_id(conversationId)}'));
}

final messagingRepositoryProvider = Provider<MessagingRepository>((ref) {
  return MessagingRepository(ref.watch(dioProvider));
});
