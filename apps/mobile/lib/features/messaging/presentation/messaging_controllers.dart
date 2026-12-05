import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/session_controller.dart';
import '../data/messaging_repository.dart';
import '../data/messaging_socket.dart';
import '../domain/conversation.dart';

/// The message list, kept current by the socket.
class InboxController extends AsyncNotifier<List<Conversation>> {
  InboxController({this.requests = false});

  /// Whether this is the request box instead of the message list.
  final bool requests;
  bool _connectedBefore = false;

  Future<List<Conversation>> _fetch() {
    final repository = ref.read(messagingRepositoryProvider);
    return requests ? repository.requests() : repository.inbox();
  }

  @override
  Future<List<Conversation>> build() async {
    ref.watch(messagingRepositoryProvider);
    final events = ref.watch(messagingSocketProvider).events.listen(_onEvent);
    ref.onDispose(events.cancel);
    return _fetch();
  }

  void _onEvent(MessagingEvent event) {
    switch (event) {
      case MessagingConnected():
        // After a reconnect, anything may have been missed.
        if (_connectedBefore) unawaited(reload());
        _connectedBefore = true;
      case ConversationChanged(:final conversation):
        _put(conversation);
      case PresenceChanged() || NotificationsChanged():
        break;
    }
  }

  void _put(Conversation conversation) {
    final current = state.value;
    if (current == null) return;
    final rest = current.where((item) => item.id != conversation.id);
    final last = conversation.lastMessage;
    if (conversation.isRequest != requests || last == null) {
      state = AsyncData(rest.toList());
      return;
    }
    state = AsyncData(
      [conversation, ...rest]..sort((a, b) {
        final first = a.lastMessage?.createdAt;
        final second = b.lastMessage?.createdAt;
        if (first == null || second == null) return 0;
        return second.compareTo(first);
      }),
    );
  }

  /// Fetches the list again without showing a loading state.
  Future<void> reload() async {
    try {
      final fresh = await _fetch();
      if (ref.mounted) state = AsyncData(fresh);
    } on MessagingFailure {
      // What is on screen stays.
    }
  }

  /// Clears the unread count of a thread the user is looking at.
  Future<void> markRead(String conversationId) async {
    final current = state.value;
    if (current != null) {
      state = AsyncData([
        for (final item in current)
          item.id == conversationId ? item.read() : item,
      ]);
    }
    try {
      await ref.read(messagingRepositoryProvider).markRead(conversationId);
    } on MessagingFailure {
      // The next visit tries again.
    }
  }

  /// Takes a thread the user deleted out of the list.
  void remove(String conversationId) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData([
      for (final item in current)
        if (item.id != conversationId) item,
    ]);
  }
}

final inboxProvider =
    AsyncNotifierProvider.autoDispose<InboxController, List<Conversation>>(
      InboxController.new,
      retry: (retryCount, error) => null,
    );

/// The request box: threads strangers started.
final requestsProvider =
    AsyncNotifierProvider.autoDispose<InboxController, List<Conversation>>(
      () => InboxController(requests: true),
      retry: (retryCount, error) => null,
    );

/// Unread messages across the message list, for the navigation badge.
final unreadMessagesProvider = Provider.autoDispose<int>((ref) {
  final inbox = ref.watch(inboxProvider).value ?? const <Conversation>[];
  return inbox.fold(0, (sum, item) => sum + item.unreadCount);
});

/// Who is online, kept current by the socket.
class PresenceController extends AsyncNotifier<Presence> {
  bool _connectedBefore = false;

  @override
  Future<Presence> build() async {
    final repository = ref.watch(messagingRepositoryProvider);
    final events = ref.watch(messagingSocketProvider).events.listen(_onEvent);
    ref.onDispose(events.cancel);
    return repository.presence();
  }

  void _onEvent(MessagingEvent event) {
    switch (event) {
      case MessagingConnected():
        if (_connectedBefore) unawaited(reload());
        _connectedBefore = true;
      case PresenceChanged(:final userId, :final online):
        final current = state.value;
        if (current == null || !current.visible) return;
        if (!online) {
          state = AsyncData(
            Presence(
              online: [
                for (final user in current.online)
                  if (user.id != userId) user,
              ],
            ),
          );
        } else if (!current.isOnline(userId)) {
          // The event carries no name or photo; the list does.
          unawaited(reload());
        }
      case ConversationChanged() || NotificationsChanged():
        break;
    }
  }

  Future<void> reload() async {
    try {
      final fresh = await ref.read(messagingRepositoryProvider).presence();
      if (ref.mounted) state = AsyncData(fresh);
    } on MessagingFailure {
      // What is known stays.
    }
  }

  /// Shows or hides the user's own presence. Throws [MessagingFailure].
  Future<void> setVisible(bool visible) async {
    final fresh = await ref
        .read(messagingRepositoryProvider)
        .setPresenceVisible(visible);
    if (ref.mounted) state = AsyncData(fresh);
  }
}

final presenceProvider =
    AsyncNotifierProvider.autoDispose<PresenceController, Presence>(
      PresenceController.new,
      retry: (retryCount, error) => null,
    );

/// The part of a thread that has been loaded so far.
class ThreadState {
  const ThreadState({
    required this.messages,
    this.nextCursor,
    this.loadingMore = false,
    this.conversation,
  });

  /// Newest first.
  final List<ChatMessage> messages;

  /// Null when the beginning of the thread has been reached.
  final String? nextCursor;
  final bool loadingMore;

  /// The latest the server said about the thread; null until it did.
  final Conversation? conversation;

  bool get hasMore => nextCursor != null;

  ThreadState copyWith({
    List<ChatMessage>? messages,
    String? Function()? nextCursor,
    bool? loadingMore,
    Conversation? conversation,
  }) {
    return ThreadState(
      messages: messages ?? this.messages,
      nextCursor: nextCursor == null ? this.nextCursor : nextCursor(),
      loadingMore: loadingMore ?? this.loadingMore,
      conversation: conversation ?? this.conversation,
    );
  }
}

/// One open thread: its messages, sending, and what arrives meanwhile.
class ThreadController extends AsyncNotifier<ThreadState> {
  ThreadController(this.conversationId);

  final String conversationId;

  @override
  Future<ThreadState> build() async {
    final repository = ref.watch(messagingRepositoryProvider);
    final events = ref.watch(messagingSocketProvider).events.listen(_onEvent);
    ref.onDispose(events.cancel);
    final page = await repository.messages(conversationId);
    _read();
    return ThreadState(messages: page.items, nextCursor: page.nextCursor);
  }

  void _read() {
    if (!ref.mounted) return;
    unawaited(ref.read(inboxProvider.notifier).markRead(conversationId));
  }

  void _onEvent(MessagingEvent event) {
    if (event is! ConversationChanged ||
        event.conversation.id != conversationId) {
      return;
    }
    final current = state.value;
    if (current == null) return;
    final message = event.message;
    state = AsyncData(
      current.copyWith(
        conversation: event.conversation,
        messages: message == null ? null : _with(current.messages, message),
      ),
    );
    final me = ref.read(sessionControllerProvider).value?.id;
    if (message != null && message.senderId != me) _read();
  }

  static List<ChatMessage> _with(List<ChatMessage> messages, ChatMessage one) {
    if (messages.any((message) => message.id == one.id)) {
      // A message that is already there changed, e.g. it was opened.
      return [
        for (final message in messages) message.id == one.id ? one : message,
      ];
    }
    return [one, ...messages]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Sends [text]. Throws [MessagingFailure].
  Future<void> send(String text) async {
    final message = await ref
        .read(messagingRepositoryProvider)
        .send(conversationId, text);
    final current = state.value;
    if (!ref.mounted || current == null) return;
    state = AsyncData(
      current.copyWith(messages: _with(current.messages, message)),
    );
  }

  /// Sends an uploaded photo or video. Throws [MessagingFailure].
  Future<void> sendMedia(String mediaId, {required bool viewOnce}) async {
    final message = await ref
        .read(messagingRepositoryProvider)
        .sendMedia(conversationId, mediaId, viewOnce: viewOnce);
    final current = state.value;
    if (!ref.mounted || current == null) return;
    state = AsyncData(
      current.copyWith(messages: _with(current.messages, message)),
    );
  }

  /// Shows a view-once message as opened, which it now is.
  void markOpened(String messageId) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        messages: [
          for (final message in current.messages)
            message.id == messageId ? message.asOpened() : message,
        ],
      ),
    );
  }

  /// Takes over what the server now says about the thread.
  void setConversation(Conversation conversation) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(conversation: conversation));
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final page = await ref
          .read(messagingRepositoryProvider)
          .messages(conversationId, cursor: current.nextCursor);
      if (!ref.mounted) return;
      final latest = state.value ?? current;
      final known = {for (final message in latest.messages) message.id};
      state = AsyncData(
        latest.copyWith(
          messages: [
            ...latest.messages,
            ...page.items.where((message) => !known.contains(message.id)),
          ],
          nextCursor: () => page.nextCursor,
          loadingMore: false,
        ),
      );
    } on MessagingFailure {
      if (!ref.mounted) return;
      state = AsyncData((state.value ?? current).copyWith(loadingMore: false));
    }
  }
}

final threadProvider = AsyncNotifierProvider.autoDispose
    .family<ThreadController, ThreadState, String>(
      ThreadController.new,
      retry: (retryCount, error) => null,
    );
