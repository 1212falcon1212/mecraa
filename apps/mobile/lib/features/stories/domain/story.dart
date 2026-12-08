import '../../../core/media/photo_picker.dart';
import '../../../core/media/video_picker.dart';
import '../../location/domain/district.dart';
import '../../network/domain/connection.dart';
import '../../posts/domain/post.dart';

/// A photo or video that is shown for 24 hours.
class Story {
  const Story({
    required this.id,
    required this.media,
    required this.district,
    required this.visibility,
    required this.createdAt,
    required this.expiresAt,
    required this.authorId,
    required this.authorUsername,
    this.authorDisplayName,
    this.authorAvatarUrl,
    this.caption,
    this.place,
    this.seenByMe = false,
    this.viewCount,
    this.archived = false,
  });

  factory Story.fromJson(Map<String, dynamic> json) {
    final place = json['place'];
    final author = json['author'] as Map<String, dynamic>;
    return Story(
      id: json['id'] as String,
      caption: json['caption'] as String?,
      media: PostMediaAsset.fromJson(json['media'] as Map<String, dynamic>),
      place: place == null
          ? null
          : Place.fromJson(place as Map<String, dynamic>),
      district: District.fromJson(json['district'] as Map<String, dynamic>),
      visibility: PostVisibility.fromJson(json['visibility'] as String),
      createdAt: DateTime.parse(json['createdAt'] as String),
      expiresAt: DateTime.parse(json['expiresAt'] as String),
      authorId: author['id'] as String,
      authorUsername: author['username'] as String,
      authorDisplayName: author['displayName'] as String?,
      authorAvatarUrl: author['avatarUrl'] as String?,
      seenByMe: json['seenByMe'] as bool? ?? false,
      viewCount: (json['viewCount'] as num?)?.toInt(),
      archived: json['archived'] as bool? ?? false,
    );
  }

  Story seen() => _copy(seenByMe: true);

  /// The same story, kept in or taken out of the user's archive.
  Story withArchived(bool value) => _copy(archived: value);

  Story _copy({bool? seenByMe, bool? archived}) => Story(
    id: id,
    caption: caption,
    media: media,
    place: place,
    district: district,
    visibility: visibility,
    createdAt: createdAt,
    expiresAt: expiresAt,
    authorId: authorId,
    authorUsername: authorUsername,
    authorDisplayName: authorDisplayName,
    authorAvatarUrl: authorAvatarUrl,
    seenByMe: seenByMe ?? this.seenByMe,
    viewCount: viewCount,
    archived: archived ?? this.archived,
  );

  final String id;
  final String? caption;
  final PostMediaAsset media;
  final Place? place;

  /// The district the story was shared in.
  final District district;
  final PostVisibility visibility;
  final DateTime createdAt;

  /// From this moment on nobody is shown the story.
  final DateTime expiresAt;
  final String authorId;
  final String authorUsername;
  final String? authorDisplayName;
  final String? authorAvatarUrl;

  /// Whether the signed-in user has watched it. True for their own.
  final bool seenByMe;

  /// How many people watched it. Null unless the story is the user's own.
  final int? viewCount;

  /// Whether the user keeps it in their archive. False for other people's.
  final bool archived;

  bool get isVideo => media.isVideo;

  /// False once the 24 hours are over; only an archived story outlives them.
  bool get isRunning => expiresAt.isAfter(DateTime.now());
}

/// One person's running stories, oldest first.
class StoryGroup {
  const StoryGroup({required this.stories, this.connected = false});

  factory StoryGroup.fromJson(Map<String, dynamic> json) {
    return StoryGroup(
      connected: json['connected'] as bool? ?? false,
      stories: [
        for (final item in json['stories'] as List<dynamic>)
          Story.fromJson(item as Map<String, dynamic>),
      ],
    );
  }

  /// Never empty.
  final List<Story> stories;

  /// True for a connection, false for someone from the district.
  final bool connected;

  String get authorId => stories.first.authorId;
  String get authorUsername => stories.first.authorUsername;
  String? get authorAvatarUrl => stories.first.authorAvatarUrl;

  bool get hasUnseen => stories.any((story) => !story.seenByMe);

  /// Where watching starts: the first story not yet seen.
  int get firstUnseen {
    final index = stories.indexWhere((story) => !story.seenByMe);
    return index < 0 ? 0 : index;
  }
}

/// What the story rail of the home screen shows.
class StoryRail {
  const StoryRail({this.mine = const [], this.groups = const []});

  factory StoryRail.fromJson(Map<String, dynamic> json) {
    return StoryRail(
      mine: [
        for (final item in json['mine'] as List<dynamic>)
          Story.fromJson(item as Map<String, dynamic>),
      ],
      groups: [
        for (final item in json['groups'] as List<dynamic>)
          if ((item as Map<String, dynamic>)['stories']
              case final List<dynamic> stories when stories.isNotEmpty)
            StoryGroup.fromJson(item),
      ],
    );
  }

  /// The signed-in user's own stories, oldest first.
  final List<Story> mine;

  /// Connections first, then the district; unseen before seen.
  final List<StoryGroup> groups;
}

/// The stories the user keeps past their 24 hours.
class StoryArchive {
  const StoryArchive({this.items = const [], this.limit = 10});

  factory StoryArchive.fromJson(Map<String, dynamic> json) {
    return StoryArchive(
      items: [
        for (final item in json['items'] as List<dynamic>)
          Story.fromJson(item as Map<String, dynamic>),
      ],
      limit: (json['limit'] as num).toInt(),
    );
  }

  /// Most recently archived first.
  final List<Story> items;

  /// How many stories the archive holds; the oldest makes room for a new one.
  final int limit;

  bool get isFull => items.length >= limit;
}

/// Someone who watched one of the user's stories.
class StoryViewer {
  const StoryViewer({required this.user, required this.viewedAt});

  factory StoryViewer.fromJson(Map<String, dynamic> json) {
    return StoryViewer(
      user: NetworkUser.fromJson(json['user'] as Map<String, dynamic>),
      viewedAt: DateTime.parse(json['viewedAt'] as String),
    );
  }

  final NetworkUser user;
  final DateTime viewedAt;
}

/// A page of viewers, most recent first.
class StoryViewerPage {
  const StoryViewerPage({required this.items, this.nextCursor});

  factory StoryViewerPage.fromJson(Map<String, dynamic> json) {
    return StoryViewerPage(
      items: [
        for (final item in json['items'] as List<dynamic>)
          StoryViewer.fromJson(item as Map<String, dynamic>),
      ],
      nextCursor: json['nextCursor'] as String?,
    );
  }

  final List<StoryViewer> items;

  /// Null when there are no more viewers.
  final String? nextCursor;
}

/// What the user composed. Exactly one of [photo] and [video] is set.
class StoryDraft {
  const StoryDraft({
    required this.caption,
    required this.visibility,
    this.photo,
    this.video,
    this.place,
  });

  final PickedPhoto? photo;
  final PickedVideo? video;
  final String caption;
  final PlaceChoice? place;
  final PostVisibility visibility;
}

/// Client-side copy of the API's limits (see `story.entity.ts`).
abstract final class StoryLimits {
  static const int captionMaxLength = 280;
}
