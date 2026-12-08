import '../../../core/media/photo_picker.dart';
import '../../../core/media/video_picker.dart';
import '../../location/domain/district.dart';

enum PostType {
  photo,
  video,
  text;

  static PostType fromJson(String value) => values.byName(value);
}

/// Who may see a post. `network` posts are for the author's connections.
enum PostVisibility {
  public,
  network;

  static PostVisibility fromJson(String value) => values.byName(value);
}

/// A photo or video attached to a post, as stored by the API.
class PostMediaAsset {
  const PostMediaAsset({
    required this.id,
    required this.url,
    required this.width,
    required this.height,
    this.isVideo = false,
    this.posterUrl,
    this.duration,
  });

  factory PostMediaAsset.fromJson(Map<String, dynamic> json) {
    final durationMs = json['durationMs'] as num?;
    return PostMediaAsset(
      id: json['id'] as String,
      // Posts only ever carry media that is ready, which has an address.
      url: json['url'] as String? ?? '',
      width: (json['width'] as num).toInt(),
      height: (json['height'] as num).toInt(),
      isVideo: json['kind'] == 'video',
      posterUrl: json['posterUrl'] as String?,
      duration: durationMs == null
          ? null
          : Duration(milliseconds: durationMs.toInt()),
    );
  }

  final String id;

  /// The photo, or the playable video.
  final String url;
  final int width;
  final int height;
  final bool isVideo;

  /// A video's still image.
  final String? posterUrl;
  final Duration? duration;

  /// The picture that stands for this asset in a grid or before playback.
  String? get imageUrl => isVideo ? posterUrl : url;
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

/// A place as search and its own screen show it.
class PlaceDetail {
  const PlaceDetail({
    required this.id,
    required this.name,
    required this.district,
    this.postCount = 0,
  });

  factory PlaceDetail.fromJson(Map<String, dynamic> json) {
    return PlaceDetail(
      id: json['id'] as String,
      name: json['name'] as String,
      district: District.fromJson(json['district'] as Map<String, dynamic>),
      postCount: (json['postCount'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String name;
  final District district;

  /// How many public posts were shared there.
  final int postCount;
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
    this.authorAvatarUrl,
    this.text,
    this.place,
    this.likeCount = 0,
    this.commentCount = 0,
    this.shareCount = 0,
    this.likedByMe = false,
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
          PostMediaAsset.fromJson(item as Map<String, dynamic>),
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
      authorAvatarUrl: author['avatarUrl'] as String?,
      likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
      commentCount: (json['commentCount'] as num?)?.toInt() ?? 0,
      shareCount: (json['shareCount'] as num?)?.toInt() ?? 0,
      likedByMe: json['likedByMe'] as bool? ?? false,
    );
  }

  /// The same post with other counters.
  Post copyWith({
    int? likeCount,
    int? commentCount,
    int? shareCount,
    bool? likedByMe,
  }) {
    return Post(
      id: id,
      type: type,
      text: text,
      media: media,
      place: place,
      district: district,
      visibility: visibility,
      commentsEnabled: commentsEnabled,
      createdAt: createdAt,
      authorId: authorId,
      authorUsername: authorUsername,
      authorDisplayName: authorDisplayName,
      authorAvatarUrl: authorAvatarUrl,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      shareCount: shareCount ?? this.shareCount,
      likedByMe: likedByMe ?? this.likedByMe,
    );
  }

  final String id;
  final PostType type;

  /// The text of a text post, or the caption of a photo or video.
  final String? text;
  final List<PostMediaAsset> media;
  final Place? place;

  /// The district the post was shared in.
  final District district;
  final PostVisibility visibility;
  final bool commentsEnabled;
  final DateTime createdAt;
  final String authorId;
  final String authorUsername;
  final String? authorDisplayName;
  final String? authorAvatarUrl;
  final int likeCount;
  final int commentCount;
  final int shareCount;

  /// Whether the signed-in user has liked the post.
  final bool likedByMe;

  /// Only public posts can be passed on to connections.
  bool get canBeShared => visibility == PostVisibility.public;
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

/// What the user composed. [photo] is set for photo posts and [video] for
/// video posts only.
class PostDraft {
  const PostDraft({
    required this.type,
    required this.text,
    required this.visibility,
    required this.commentsEnabled,
    this.photo,
    this.video,
    this.place,
  });

  final PostType type;
  final String text;
  final PickedPhoto? photo;
  final PickedVideo? video;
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
}

/// Collapses runs of whitespace and trims, like the API does.
String cleanPlaceName(String name) =>
    name.trim().replaceAll(RegExp(r'\s+'), ' ');
