import 'dart:typed_data';

import '../../location/domain/district.dart';

enum PostType {
  photo,
  text;

  static PostType fromJson(String value) => values.byName(value);
}

/// Who may see a post. `network` posts are for the author's connections.
enum PostVisibility {
  public,
  network;

  static PostVisibility fromJson(String value) => values.byName(value);
}

/// A photo attached to a post, as stored by the API.
class PostPhotoAsset {
  const PostPhotoAsset({
    required this.id,
    required this.url,
    required this.width,
    required this.height,
  });

  factory PostPhotoAsset.fromJson(Map<String, dynamic> json) {
    return PostPhotoAsset(
      id: json['id'] as String,
      url: json['url'] as String,
      width: (json['width'] as num).toInt(),
      height: (json['height'] as num).toInt(),
    );
  }

  final String id;
  final String url;
  final int width;
  final int height;
}

/// A venue in a district that posts can be tagged with.
class Place {
  const Place({required this.id, required this.name});

  factory Place.fromJson(Map<String, dynamic> json) {
    return Place(id: json['id'] as String, name: json['name'] as String);
  }

  final String id;
  final String name;
}

/// The place picked for a new post: one that exists, or a new name.
sealed class PlaceChoice {
  const PlaceChoice();

  String get name;
}

class ExistingPlace extends PlaceChoice {
  const ExistingPlace(this.place);

  final Place place;

  @override
  String get name => place.name;
}

class NewPlace extends PlaceChoice {
  const NewPlace(this.name);

  @override
  final String name;
}

class Post {
  const Post({
    required this.id,
    required this.type,
    required this.media,
    required this.district,
    required this.visibility,
    required this.commentsEnabled,
    required this.createdAt,
    required this.authorId,
    required this.authorUsername,
    this.authorDisplayName,
    this.text,
    this.place,
  });

  factory Post.fromJson(Map<String, dynamic> json) {
    final place = json['place'];
    final author = json['author'] as Map<String, dynamic>;
    return Post(
      id: json['id'] as String,
      type: PostType.fromJson(json['type'] as String),
      text: json['text'] as String?,
      media: [
        for (final item in json['media'] as List<dynamic>)
          PostPhotoAsset.fromJson(item as Map<String, dynamic>),
      ],
      place: place == null
          ? null
          : Place.fromJson(place as Map<String, dynamic>),
      district: District.fromJson(json['district'] as Map<String, dynamic>),
      visibility: PostVisibility.fromJson(json['visibility'] as String),
      commentsEnabled: json['commentsEnabled'] as bool,
      createdAt: DateTime.parse(json['createdAt'] as String),
      authorId: author['id'] as String,
      authorUsername: author['username'] as String,
      authorDisplayName: author['displayName'] as String?,
    );
  }

  final String id;
  final PostType type;

  /// The text of a text post, or a photo's caption.
  final String? text;
  final List<PostPhotoAsset> media;
  final Place? place;

  /// The district the post was shared in.
  final District district;
  final PostVisibility visibility;
  final bool commentsEnabled;
  final DateTime createdAt;
  final String authorId;
  final String authorUsername;
  final String? authorDisplayName;
}

class PostPage {
  const PostPage({required this.items, this.nextCursor});

  factory PostPage.fromJson(Map<String, dynamic> json) {
    return PostPage(
      items: [
        for (final item in json['items'] as List<dynamic>)
          Post.fromJson(item as Map<String, dynamic>),
      ],
      nextCursor: json['nextCursor'] as String?,
    );
  }

  final List<Post> items;

  /// Null when there are no more posts.
  final String? nextCursor;
}

/// A photo the user picked, held in memory until it is uploaded.
class PickedPhoto {
  const PickedPhoto({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

/// What the user composed. [photo] is set for photo posts only.
class PostDraft {
  const PostDraft({
    required this.type,
    required this.text,
    required this.visibility,
    required this.commentsEnabled,
    this.photo,
    this.place,
  });

  final PostType type;
  final String text;
  final PickedPhoto? photo;
  final PlaceChoice? place;
  final PostVisibility visibility;
  final bool commentsEnabled;
}

/// Client-side copy of the API's limits (see `post.entity.ts` and
/// `photo-processor.ts` on the backend).
abstract final class PostLimits {
  static const int textMaxLength = 280;
  static const int captionMaxLength = 2200;
  static const int placeNameMinLength = 2;
  static const int placeNameMaxLength = 80;
  static const int photoMaxBytes = 10 * 1024 * 1024;

  /// Photos are scaled down to this edge before upload; the API does the
  /// same, so nothing is lost and uploads stay small.
  static const double photoMaxEdge = 2048;
}

/// Collapses runs of whitespace and trims, like the API does.
String cleanPlaceName(String name) =>
    name.trim().replaceAll(RegExp(r'\s+'), ' ');
