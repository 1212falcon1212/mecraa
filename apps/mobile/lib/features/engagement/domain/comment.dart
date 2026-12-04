/// A comment on a post.
class Comment {
  const Comment({
    required this.id,
    required this.text,
    required this.createdAt,
    required this.authorId,
    required this.authorUsername,
    this.authorAvatarUrl,
  });

  factory Comment.fromJson(Map<String, dynamic> json) {
    final author = json['author'] as Map<String, dynamic>;
    return Comment(
      id: json['id'] as String,
      text: json['text'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      authorId: author['id'] as String,
      authorUsername: author['username'] as String,
      authorAvatarUrl: author['avatarUrl'] as String?,
    );
  }

  final String id;
  final String text;
  final DateTime createdAt;
  final String authorId;
  final String authorUsername;
  final String? authorAvatarUrl;
}

class CommentPage {
  const CommentPage({required this.items, this.nextCursor});

  factory CommentPage.fromJson(Map<String, dynamic> json) {
    return CommentPage(
      items: [
        for (final item in json['items'] as List<dynamic>)
          Comment.fromJson(item as Map<String, dynamic>),
      ],
      nextCursor: json['nextCursor'] as String?,
    );
  }

  final List<Comment> items;

  /// Null when there are no more comments.
  final String? nextCursor;
}

/// Client-side copy of the API's limit (see `engagement.entities.ts`).
abstract final class CommentLimits {
  static const int maxLength = 500;
}
