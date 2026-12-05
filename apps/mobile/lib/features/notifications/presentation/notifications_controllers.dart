import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../messaging/data/messaging_socket.dart';
import '../../messaging/domain/conversation.dart';
import '../data/notifications_repository.dart';
import '../domain/app_notification.dart';

/// What the notification centre shows.
class NotificationsState {
  const NotificationsState({
    required this.items,
    this.nextCursor,
    this.loadingMore = false,
  });

  final List<AppNotification> items;
  final String? nextCursor;
  final bool loadingMore;

  bool get hasMore => nextCursor != null;
}

/// The list behind the notification centre. Opening it marks everything
/// as read; the lines keep the unread look they were fetched with.
class NotificationsController extends AsyncNotifier<NotificationsState> {
  @override
  Future<NotificationsState> build() async {
    final repository = ref.watch(notificationsRepositoryProvider);
    final page = await repository.list();
    if (page.items.any((item) => !item.read)) {
      unawaited(ref.read(unreadNotificationsProvider.notifier).markRead());
    }
    return NotificationsState(items: page.items, nextCursor: page.nextCursor);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(
      NotificationsState(
        items: current.items,
        nextCursor: current.nextCursor,
        loadingMore: true,
      ),
    );
    try {
      final page = await ref
          .read(notificationsRepositoryProvider)
          .list(cursor: current.nextCursor);
      if (!ref.mounted) return;
      state = AsyncData(
        NotificationsState(
          items: [...current.items, ...page.items],
          nextCursor: page.nextCursor,
        ),
      );
    } on NotificationFailure {
      if (ref.mounted) state = AsyncData(current);
    }
  }

  /// Takes a line out, once what it asked for is done.
  void remove(String id) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      NotificationsState(
        items: [
          for (final item in current.items)
            if (item.id != id) item,
        ],
        nextCursor: current.nextCursor,
      ),
    );
  }
}

final notificationsProvider =
    AsyncNotifierProvider.autoDispose<
      NotificationsController,
      NotificationsState
    >(NotificationsController.new, retry: (retryCount, error) => null);

/// How many notifications are unread, kept current by the socket.
class UnreadNotificationsController extends Notifier<int> {
  bool _connectedBefore = false;

  @override
  int build() {
    ref.watch(notificationsRepositoryProvider);
    final events = ref.watch(messagingSocketProvider).events.listen(_onEvent);
    ref.onDispose(events.cancel);
    unawaited(_fetch());
    return 0;
  }

  void _onEvent(MessagingEvent event) {
    switch (event) {
      case MessagingConnected():
        // After a reconnect, anything may have been missed.
        if (_connectedBefore) unawaited(_fetch());
        _connectedBefore = true;
      case NotificationsChanged(:final unreadCount):
        state = unreadCount;
      case ConversationChanged() || PresenceChanged():
        break;
    }
  }

  Future<void> _fetch() async {
    try {
      final count = await ref
          .read(notificationsRepositoryProvider)
          .unreadCount();
      if (ref.mounted) state = count;
    } on NotificationFailure {
      // The dot stays as it is.
    }
  }

  Future<void> markRead() async {
    try {
      await ref.read(notificationsRepositoryProvider).markRead();
      if (ref.mounted) state = 0;
    } on NotificationFailure {
      // Still unread; the next opening tries again.
    }
  }
}

final unreadNotificationsProvider =
    NotifierProvider<UnreadNotificationsController, int>(
      UnreadNotificationsController.new,
    );

/// Which kinds of push the signed-in user wants.
class NotificationPreferencesController
    extends AsyncNotifier<NotificationPreferences> {
  @override
  Future<NotificationPreferences> build() {
    return ref.watch(notificationsRepositoryProvider).preferences();
  }

  /// Shows the change at once and takes it back if it cannot be saved.
  /// Throws [NotificationFailure].
  Future<void> set(PushTopic topic, {required bool on}) async {
    final before = state.value;
    if (before == null) return;
    state = AsyncData(before.withTopic(topic, on: on));
    try {
      final saved = await ref
          .read(notificationsRepositoryProvider)
          .setPreference(topic, on: on);
      if (ref.mounted) state = AsyncData(saved);
    } on NotificationFailure {
      if (ref.mounted) state = AsyncData(before);
      rethrow;
    }
  }
}

final notificationPreferencesProvider =
    AsyncNotifierProvider.autoDispose<
      NotificationPreferencesController,
      NotificationPreferences
    >(
      NotificationPreferencesController.new,
      retry: (retryCount, error) => null,
    );
