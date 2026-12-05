import '../../network/domain/connection.dart';

/// What a notification reports.
enum NotificationKind {
  connectionRequest,
  connectionAccepted,
  like,
  comment,
  share,
}

/// One line of the notification centre.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.actors,
    required this.actorCount,
    required this.createdAt,
    this.postId,
    this.requestId,
    this.preview,
    this.read = false,
  });

  /// Null for a kind this version does not know.
  static AppNotification? fromJson(Map<String, dynamic> json) {
    final kind = switch (json['type']) {
      'connection_request' => NotificationKind.connectionRequest,
      'connection_accepted' => NotificationKind.connectionAccepted,
      'like' => NotificationKind.like,
      'comment' => NotificationKind.comment,
      'share' => NotificationKind.share,
      _ => null,
    };
    final actors = [
      for (final actor in json['actors'] as List<dynamic>)
        NetworkUser.fromJson(actor as Map<String, dynamic>),
    ];
    if (kind == null || actors.isEmpty) return null;
    return AppNotification(
      id: json['id'] as String,
      kind: kind,
      actors: actors,
      actorCount: json['actorCount'] as int,
      postId: json['postId'] as String?,
      requestId: json['requestId'] as String?,
      preview: json['preview'] as String?,
      read: json['read'] as bool,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  final String id;
  final NotificationKind kind;

  /// The people behind it, most recent first; never empty.
  final List<NetworkUser> actors;

  /// Everyone behind it; likes on one post share a line.
  final int actorCount;
  final String? postId;

  /// The open request of a [NotificationKind.connectionRequest].
  final String? requestId;

  /// The start of the comment, for a comment.
  final String? preview;
  final bool read;
  final DateTime createdAt;

  /// The most recent person behind it.
  NetworkUser get actor => actors.first;
}

/// A page of notifications, newest first.
class NotificationPage {
  const NotificationPage({required this.items, this.nextCursor});

  final List<AppNotification> items;
  final String? nextCursor;
}

/// A kind of push the user can turn off.
enum PushTopic {
  likes,
  comments,
  shares,
  connections,
  messages;

  /// The field of the API's preferences that holds it.
  String get field => name;
}

/// Which kinds of push the user wants.
class NotificationPreferences {
  const NotificationPreferences(this._on);

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) {
    return NotificationPreferences({
      for (final topic in PushTopic.values)
        if (json[topic.field] != false) topic,
    });
  }

  final Set<PushTopic> _on;

  bool wants(PushTopic topic) => _on.contains(topic);

  NotificationPreferences withTopic(PushTopic topic, {required bool on}) {
    return NotificationPreferences({
      for (final other in PushTopic.values)
        if (other == topic ? on : wants(other)) other,
    });
  }
}

/// A notifications request that did not succeed.
class NotificationFailure implements Exception {
  const NotificationFailure({required this.offline});

  /// True when the API could not be reached at all.
  final bool offline;

  @override
  String toString() => 'NotificationFailure(offline: $offline)';
}
