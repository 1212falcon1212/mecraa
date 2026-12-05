import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_provider.dart';
import '../domain/app_notification.dart';

/// The notification centre. Every method throws [NotificationFailure].
class NotificationsRepository {
  const NotificationsRepository(this._dio);

  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (error) {
      throw NotificationFailure(offline: error.response == null);
    }
  }

  Future<NotificationPage> list({String? cursor}) => _guard(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/notifications',
      queryParameters: {'cursor': ?cursor},
    );
    final body = response.data!;
    return NotificationPage(
      items: [
        for (final item in body['items'] as List<dynamic>)
          ?AppNotification.fromJson(item as Map<String, dynamic>),
      ],
      nextCursor: body['nextCursor'] as String?,
    );
  });

  Future<int> unreadCount() => _guard(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/notifications/unread-count',
    );
    return response.data!['count'] as int;
  });

  Future<NotificationPreferences> preferences() => _guard(() async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/notifications/preferences',
    );
    return NotificationPreferences.fromJson(response.data!);
  });

  /// Turns one kind of push on or off; returns all of them.
  Future<NotificationPreferences> setPreference(
    PushTopic topic, {
    required bool on,
  }) => _guard(() async {
    final response = await _dio.put<Map<String, dynamic>>(
      '/notifications/preferences',
      data: {topic.field: on},
    );
    return NotificationPreferences.fromJson(response.data!);
  });

  /// Marks everything as read.
  Future<void> markRead() =>
      _guard(() => _dio.post<void>('/notifications/read'));
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>((
  ref,
) {
  return NotificationsRepository(ref.watch(dioProvider));
});
