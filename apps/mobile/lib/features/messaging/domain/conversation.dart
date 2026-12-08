import 'package:dio/dio.dart';

import '../../network/domain/connection.dart';
import '../../posts/domain/post.dart';
import '../../stories/domain/story.dart';

enum ChatMessageType { text, post, photo, video, story }

/// What a story answer says when the reader only tapped the heart.
const String storyHeart = '❤️';

/// One message of a conversation.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.type,
    required this.createdAt,
    this.text,
    this.post,
    this.story,
    this.media,
    this.viewOnce = false,
    this.opened = false,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final post = json['post'];
    final story = json['story'];
    final media = json['media'];
    return ChatMessage(
      id: json['id'] as String,
      conversationId: json['conversationId'] as String,
      senderId: json['senderId'] as String,
      type: switch (json['type']) {
        'post' => ChatMessageType.post,
        'photo' => ChatMessageType.photo,
        'video' => ChatMessageType.video,
        'story' => ChatMessageType.story,
        _ => ChatMessageType.text,
      },
      media: media is Map<String, dynamic>
          ? PostMediaAsset.fromJson(media)
          : null,
      viewOnce: json['viewOnce'] as bool? ?? false,
      opened: json['opened'] as bool? ?? false,
      text: json['text'] as String?,
      post: post is Map<String, dynamic> ? Post.fromJson(post) : null,
      story: story is Map<String, dynamic> ? Story.fromJson(story) : null,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  final String id;
  final String conversationId;
  final String senderId;
  final ChatMessageType type;

  /// Null for a shared post.
  final String? text;

  /// The shared post; null when it is gone or hidden from the reader.
  final Post? post;

  /// The story a `story` message answers; null when it has ended, was
  /// deleted or is hidden from the reader. The answer itself is [text].
  final Story? story;

  /// The photo or video. Null for a view-once message, whose file is
  /// fetched once when the recipient opens it.
  final PostMediaAsset? media;

  /// The recipient can open the media a single time.
  final bool viewOnce;

  /// View-once only: the recipient has opened it.
  final bool opened;
  final DateTime createdAt;

  bool get isMedia =>
      type == ChatMessageType.photo || type == ChatMessageType.video;

  ChatMessage asOpened() => ChatMessage(
    id: id,
    conversationId: conversationId,
    senderId: senderId,
    type: type,
    createdAt: createdAt,
    viewOnce: viewOnce,
    opened: true,
  );
}

/// The signed-in user's view of their thread with [peer].
class Conversation {
  const Conversation({
    required this.id,
    required this.peer,
    this.isRequest = false,
    this.unreadCount = 0,
    this.lastMessage,
    this.canSend = true,
    this.awaitingAcceptance = false,
  });

  factory Conversation.fromJson(Map<String, dynamic> json) {
    final last = json['lastMessage'];
    return Conversation(
      id: json['id'] as String,
      peer: NetworkUser.fromJson(json['peer'] as Map<String, dynamic>),
      isRequest: json['state'] == 'request',
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      lastMessage: last is Map<String, dynamic>
          ? ChatMessage.fromJson(last)
          : null,
      canSend: json['canSend'] as bool? ?? true,
      awaitingAcceptance: json['awaitingAcceptance'] as bool? ?? false,
    );
  }

  final String id;
  final NetworkUser peer;

  /// True while the thread waits in the request box.
  final bool isRequest;
  final int unreadCount;
  final ChatMessage? lastMessage;

  /// False when the user may not write right now.
  final bool canSend;

  /// True while the user's first message to a stranger is unanswered.
  final bool awaitingAcceptance;

  Conversation read() => Conversation(
    id: id,
    peer: peer,
    isRequest: isRequest,
    lastMessage: lastMessage,
    canSend: canSend,
    awaitingAcceptance: awaitingAcceptance,
  );
}

/// A page of a thread, newest first.
class ChatPage {
  const ChatPage({required this.items, this.nextCursor});

  factory ChatPage.fromJson(Map<String, dynamic> json) {
    return ChatPage(
      items: [
        for (final item in json['items'] as List<dynamic>)
          ChatMessage.fromJson(item as Map<String, dynamic>),
      ],
      nextCursor: json['nextCursor'] as String?,
    );
  }

  final List<ChatMessage> items;
  final String? nextCursor;
}

/// What the server pushes over the socket.
sealed class MessagingEvent {
  const MessagingEvent();
}

/// The socket (re)connected; anything may have changed while it was away.
class MessagingConnected extends MessagingEvent {
  const MessagingConnected();
}

/// A conversation changed. [message] is the new message when that is what
/// happened, otherwise null.
class ConversationChanged extends MessagingEvent {
  const ConversationChanged(this.conversation, [this.message]);

  final Conversation conversation;
  final ChatMessage? message;
}

/// A connection came online or went offline.
class PresenceChanged extends MessagingEvent {
  const PresenceChanged(this.userId, {required this.online});

  final String userId;
  final bool online;
}

/// The number of unread notifications changed.
class NotificationsChanged extends MessagingEvent {
  const NotificationsChanged(this.unreadCount);

  final int unreadCount;
}

/// Who is online, as far as the signed-in user may know.
class Presence {
  const Presence({this.visible = true, this.online = const []});

  factory Presence.fromJson(Map<String, dynamic> json) {
    return Presence(
      visible: json['visible'] as bool? ?? true,
      online: [
        for (final item in json['online'] as List<dynamic>? ?? const [])
          NetworkUser.fromJson(item as Map<String, dynamic>),
      ],
    );
  }

  /// Whether the user shows their own presence. Hiding it also hides
  /// everyone else's from them.
  final bool visible;

  /// The user's connections who are online.
  final List<NetworkUser> online;

  bool isOnline(String userId) => online.any((user) => user.id == userId);
}

enum MessagingFailureCode {
  /// A block stands between the two.
  notAllowed,

  /// The first message to a stranger has not been accepted yet.
  requestPending,

  /// A view-once message that has been opened before.
  alreadyOpened,
  notFound,
  network,
  unknown,
}

/// A messaging request that did not succeed, in a form the UI can explain.
class MessagingFailure implements Exception {
  const MessagingFailure(this.code);

  /// Maps an API error (see `messaging.errors.ts` on the backend) or a
  /// transport error to a failure.
  factory MessagingFailure.fromDio(DioException error) {
    final response = error.response;
    if (response == null) {
      return const MessagingFailure(MessagingFailureCode.network);
    }
    final body = response.data;
    final code = body is Map ? body['code'] : null;
    return MessagingFailure(switch (code) {
      'message_not_allowed' => MessagingFailureCode.notAllowed,
      'message_request_pending' => MessagingFailureCode.requestPending,
      'message_already_opened' => MessagingFailureCode.alreadyOpened,
      'conversation_not_found' ||
      'message_not_found' ||
      'story_not_found' ||
      'user_not_found' => MessagingFailureCode.notFound,
      _ => MessagingFailureCode.unknown,
    });
  }

  final MessagingFailureCode code;

  @override
  String toString() => 'MessagingFailure($code)';
}
