import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:mecraa/features/auth/data/auth_repository.dart';
import 'package:mecraa/features/auth/data/session_store.dart';
import 'package:mecraa/features/auth/domain/auth_models.dart';
import 'package:mecraa/features/health/data/health_repository.dart';
import 'package:mecraa/features/health/domain/health_status.dart';
import 'package:mecraa/features/location/data/district_repository.dart';
import 'package:mecraa/features/location/data/location_service.dart';
import 'package:mecraa/features/location/domain/district.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:mecraa/core/media/photo_picker.dart';
import 'package:mecraa/core/media/video_picker.dart';
import 'package:mecraa/core/widgets/connection_button.dart';
import 'package:mecraa/features/engagement/data/engagement_repository.dart';
import 'package:mecraa/features/engagement/domain/comment.dart';
import 'package:mecraa/features/feed/data/feed_repository.dart';
import 'package:mecraa/features/messaging/data/messaging_repository.dart';
import 'package:mecraa/features/messaging/data/messaging_socket.dart';
import 'package:mecraa/features/messaging/domain/conversation.dart';
import 'package:mecraa/features/network/data/network_repository.dart';
import 'package:mecraa/features/network/domain/connection.dart';
import 'package:mecraa/features/notifications/data/notifications_repository.dart';
import 'package:mecraa/features/notifications/domain/app_notification.dart';
import 'package:mecraa/features/posts/data/post_repository.dart';
import 'package:mecraa/features/posts/domain/post.dart';
import 'package:mecraa/features/posts/domain/post_failure.dart';
import 'package:mecraa/features/profile/data/profile_repository.dart';
import 'package:mecraa/features/profile/domain/profile.dart';
import 'package:mecraa/features/profile/domain/profile_failure.dart';
import 'package:mecraa/features/search/data/search_repository.dart';
import 'package:mecraa/features/search/domain/search.dart';
import 'package:mecraa/features/stories/data/story_repository.dart';
import 'package:mecraa/features/stories/domain/story.dart';

const kadikoy = District(
  id: 7,
  name: 'Kadıköy',
  provinceCode: 34,
  provinceName: 'İstanbul',
);

const uskudar = District(
  id: 8,
  name: 'Üsküdar',
  provinceCode: 34,
  provinceName: 'İstanbul',
);

const testUser = AuthUser(
  id: 'user-1',
  phone: '+905321234567',
  accountType: 'individual',
  email: 'sahin@example.com',
  hasPassword: true,
  username: 'sahin.k',
  displayName: 'Şahin Kaya',
  bio: 'Kadıköy sokaklarında.',
  district: kadikoy,
);

/// Another user, as the public profile endpoint returns them.
const defne = PublicProfile(
  id: 'user-2',
  username: 'defne.kaya',
  displayName: 'Defne Kaya',
  bio: 'Ege sabahları ve sakin rotalar.',
  district: uskudar,
  stats: ProfileStats(engagementScore: 960, postCount: 68, networkCount: 12400),
);

/// Has a district but has not set up a profile yet.
const profilelessUser = AuthUser(
  id: 'user-1',
  phone: '+905321234567',
  accountType: 'individual',
  district: kadikoy,
);

const profilelessSession = StoredSession(
  tokens: AuthTokens(accessToken: 'access-1', refreshToken: 'refresh-1'),
  user: profilelessUser,
);

/// Freshly signed up: the district has not been determined yet.
const newUser = AuthUser(
  id: 'user-1',
  phone: '+905321234567',
  accountType: 'individual',
);

const newUserSession = StoredSession(
  tokens: AuthTokens(accessToken: 'access-1', refreshToken: 'refresh-1'),
  user: newUser,
);

const testSession = StoredSession(
  tokens: AuthTokens(accessToken: 'access-1', refreshToken: 'refresh-1'),
  user: testUser,
);

class InMemorySessionStore implements SessionStore {
  InMemorySessionStore([this.session]);

  StoredSession? session;

  @override
  Future<StoredSession?> read() async => session;

  @override
  Future<void> write(StoredSession session) async => this.session = session;

  @override
  Future<void> clear() async => session = null;
}

class FakeAuthRepository implements AuthRepository {
  Future<OtpChallenge> Function(String phone)? onRequestOtp;
  Future<StoredSession> Function(String phone, String code)? onVerifyOtp;
  Future<void> Function()? onLogout;
  Future<StoredSession> Function(String identifier, String password)? onLogin;
  Future<StoredSession> Function(String phone, String code, String password)?
  onResetPassword;

  /// Thrown by the next [setPassword] calls when set.
  Object? setPasswordError;

  final List<String> requestedPhones = [];
  final List<OtpPurpose> requestedPurposes = [];
  final List<String> verifiedCodes = [];
  final List<({String identifier, String password})> logins = [];
  final List<({String phone, String code, String password})> resets = [];
  final List<String> passwordsSet = [];
  int logoutCalls = 0;

  @override
  Future<OtpChallenge> requestOtp(
    String phone, {
    OtpPurpose purpose = OtpPurpose.register,
  }) async {
    requestedPhones.add(phone);
    requestedPurposes.add(purpose);
    final challenge =
        await (onRequestOtp?.call(phone) ??
            Future.value(OtpChallenge(phone: phone, resendInSeconds: 60)));
    return OtpChallenge(
      phone: challenge.phone,
      resendInSeconds: challenge.resendInSeconds,
      purpose: purpose,
    );
  }

  @override
  Future<StoredSession> login({
    required String identifier,
    required String password,
  }) {
    logins.add((identifier: identifier, password: password));
    return onLogin?.call(identifier, password) ?? Future.value(testSession);
  }

  @override
  Future<StoredSession> resetPassword({
    required String phone,
    required String code,
    required String password,
  }) {
    resets.add((phone: phone, code: code, password: password));
    return onResetPassword?.call(phone, code, password) ??
        Future.value(testSession);
  }

  @override
  Future<void> setPassword(String password) async {
    if (setPasswordError case final error?) throw error;
    passwordsSet.add(password);
  }

  @override
  Future<StoredSession> verifyOtp({
    required String phone,
    required String code,
  }) {
    verifiedCodes.add(code);
    return onVerifyOtp?.call(phone, code) ?? Future.value(testSession);
  }

  @override
  Future<void> logout() {
    logoutCalls++;
    return onLogout?.call() ?? Future.value();
  }
}

class FakeHealthRepository implements HealthRepository {
  FakeHealthRepository([this._fetch]);

  final Future<HealthStatus> Function()? _fetch;
  int calls = 0;

  @override
  Future<HealthStatus> fetch() {
    calls++;
    return _fetch?.call() ??
        Future.value(const HealthStatus(isOk: true, isDatabaseUp: true));
  }
}

class FakeLocationService implements LocationService {
  FakeLocationService([this.result = const LocationDenied()]);

  LocationResult result;
  Future<LocationResult> Function()? onCurrentPosition;

  /// The `askPermission` argument of every call, in order.
  final List<bool> askedPermission = [];
  int appSettingsOpened = 0;
  int locationSettingsOpened = 0;

  @override
  Future<LocationResult> currentPosition({required bool askPermission}) {
    askedPermission.add(askPermission);
    return onCurrentPosition?.call() ?? Future.value(result);
  }

  @override
  Future<void> openAppSettings() async => appSettingsOpened++;

  @override
  Future<void> openLocationSettings() async => locationSettingsOpened++;
}

class FakeDistrictRepository implements DistrictRepository {
  Future<District> Function(double latitude, double longitude)?
  onSetFromPosition;
  Future<List<Province>> Function()? onProvinces;
  Future<District> Function(int districtId)? onSetManually;

  final List<(double, double)> positions = [];
  final List<int> manualIds = [];

  @override
  Future<District> setFromPosition({
    required double latitude,
    required double longitude,
  }) {
    positions.add((latitude, longitude));
    return onSetFromPosition?.call(latitude, longitude) ??
        Future.value(kadikoy);
  }

  @override
  Future<District> setManually(int districtId) {
    manualIds.add(districtId);
    return onSetManually?.call(districtId) ??
        Future.value(districtId == uskudar.id ? uskudar : kadikoy);
  }

  @override
  Future<List<Province>> provinces() {
    return onProvinces?.call() ??
        Future.value(const [
          Province(code: 6, name: 'Ankara'),
          Province(code: 34, name: 'İstanbul'),
        ]);
  }

  @override
  Future<List<District>> districts(int provinceCode) {
    return Future.value(provinceCode == 34 ? const [kadikoy, uskudar] : []);
  }
}

/// Behaves like the API for the user held in [store]: reads return that
/// user, and updates are applied to a copy of it.
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository(this.store);

  final InMemorySessionStore store;

  ProfileStats stats = ProfileStats.zero;
  Future<MyProfile> Function()? onFetchMine;
  Future<UsernameStatus> Function(String username)? onCheckUsername;

  /// Thrown by the next [update] calls when set.
  Object? updateError;

  /// Public profiles by username; other names are not found.
  final Map<String, PublicProfile> others = {defne.username: defne};
  Future<PublicProfile> Function(String username)? onFetchByUsername;
  final List<String> fetchedUsernames = [];

  int fetchCalls = 0;

  /// Thrown by the next [setAvatar] and [removeAvatar] calls when set.
  Object? avatarError;
  final List<PickedPhoto> avatarUploads = [];
  int avatarRemovals = 0;
  final List<String> checkedUsernames = [];
  final List<({String? username, String? displayName, String? bio})> updates =
      [];

  /// The e-mail address of each [update] call; null when it was not sent.
  final List<String?> emailUpdates = [];

  /// Thrown by an [update] that sends this address.
  String? takenEmail;

  @override
  Future<MyProfile> fetchMine() {
    fetchCalls++;
    return onFetchMine?.call() ??
        Future.value(MyProfile(user: store.session!.user, stats: stats));
  }

  @override
  Future<PublicProfile> fetchByUsername(String username) async {
    fetchedUsernames.add(username);
    if (onFetchByUsername case final fetch?) return fetch(username);
    final profile = others[username];
    if (profile == null) {
      throw const ProfileFailure(ProfileFailureCode.userNotFound);
    }
    return profile;
  }

  @override
  Future<MyProfile> update({
    String? username,
    String? displayName,
    String? bio,
    String? email,
  }) async {
    updates.add((username: username, displayName: displayName, bio: bio));
    emailUpdates.add(email);
    if (updateError case final error?) throw error;
    if (email != null && email == takenEmail) {
      throw const ProfileFailure(ProfileFailureCode.emailTaken);
    }
    final user = store.session!.user;
    return MyProfile(
      user: AuthUser(
        id: user.id,
        phone: user.phone,
        accountType: user.accountType,
        email: email ?? user.email,
        hasPassword: user.hasPassword,
        username: username ?? user.username,
        displayName: displayName ?? user.displayName,
        bio: bio == null ? user.bio : (bio.isEmpty ? null : bio),
        avatarUrl: user.avatarUrl,
        district: user.district,
      ),
      stats: stats,
    );
  }

  @override
  Future<MyProfile> setAvatar(PickedPhoto photo) async {
    if (avatarError case final error?) throw error;
    avatarUploads.add(photo);
    return _withAvatar('https://media.test/avatar-${avatarUploads.length}.jpg');
  }

  @override
  Future<MyProfile> removeAvatar() async {
    if (avatarError case final error?) throw error;
    avatarRemovals++;
    return _withAvatar(null);
  }

  MyProfile _withAvatar(String? avatarUrl) {
    final user = store.session!.user;
    return MyProfile(
      user: AuthUser(
        id: user.id,
        phone: user.phone,
        accountType: user.accountType,
        email: user.email,
        hasPassword: user.hasPassword,
        username: user.username,
        displayName: user.displayName,
        bio: user.bio,
        avatarUrl: avatarUrl,
        district: user.district,
      ),
      stats: stats,
    );
  }

  @override
  Future<UsernameStatus> checkUsername(String username) {
    checkedUsernames.add(username);
    return onCheckUsername?.call(username) ??
        Future.value(UsernameStatus.available);
  }
}

/// A valid 1x1 PNG, for anything that has to decode an image in a test.
final Uint8List tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

const montag = Place(id: 'place-1', name: 'Montag Coffee');
const modaSahil = Place(id: 'place-2', name: 'Moda Sahil Parkı');

/// Builds a post by [testUser] unless another author is given.
Post testPost(
  String id, {
  PostType type = PostType.text,
  String? text,
  String? photoUrl,
  Place? place,
  PostVisibility visibility = PostVisibility.public,
  DateTime? createdAt,
  String authorId = 'user-1',
  String authorUsername = 'sahin.k',
}) {
  return Post(
    id: id,
    type: type,
    text: text,
    media: [
      if (photoUrl != null)
        PostMediaAsset(id: 'media-$id', url: photoUrl, width: 3, height: 4),
    ],
    place: place,
    district: kadikoy,
    visibility: visibility,
    commentsEnabled: true,
    createdAt: createdAt ?? DateTime.now(),
    authorId: authorId,
    authorUsername: authorUsername,
  );
}

/// Behaves like the posts API: created posts by [testUser] show up at the
/// top of that user's list.
class FakePostRepository implements PostRepository {
  /// Posts per username, newest first.
  final Map<String, List<Post>> byUser = {};
  List<Place> places = const [montag, modaSahil];
  int pageSize = 24;

  /// Thrown by the next calls of the matching method when set.
  Object? uploadError;
  Object? createError;
  Object? listError;
  Object? placesError;

  /// Runs before a post is created, e.g. to hold the request open.
  Future<void> Function()? beforeCreate;

  final List<PickedPhoto> uploads = [];
  final List<({PostDraft draft, String? mediaId})> created = [];
  final List<({String username, String? cursor})> listed = [];
  final List<String> placeQueries = [];

  @override
  Future<String> uploadPhoto(PickedPhoto photo) async {
    uploads.add(photo);
    if (uploadError case final error?) throw error;
    return 'media-${uploads.length}';
  }

  final List<PickedVideo> videoUploads = [];
  final List<String> awaitedVideos = [];
  Object? videoError;

  @override
  Future<String> uploadVideo(
    PickedVideo video, {
    void Function(double fraction)? onProgress,
  }) async {
    videoUploads.add(video);
    if (uploadError case final error?) throw error;
    onProgress?.call(1);
    return 'video-${videoUploads.length}';
  }

  @override
  Future<void> waitForVideo(String mediaId) async {
    awaitedVideos.add(mediaId);
    if (videoError case final error?) throw error;
  }

  @override
  Future<Post> create(PostDraft draft, {String? mediaId}) async {
    created.add((draft: draft, mediaId: mediaId));
    await beforeCreate?.call();
    if (createError case final error?) throw error;
    final place = draft.place;
    final post = Post(
      id: 'post-${created.length}',
      type: draft.type,
      text: draft.text.trim().isEmpty ? null : draft.text.trim(),
      media: [
        if (mediaId != null)
          PostMediaAsset(
            id: mediaId,
            url: 'https://media.test/$mediaId.jpg',
            width: 3,
            height: 4,
            isVideo: draft.type == PostType.video,
            posterUrl: draft.type == PostType.video
                ? 'https://media.test/$mediaId-poster.jpg'
                : null,
          ),
      ],
      place: switch (place) {
        ExistingPlace(:final place) => place,
        NewPlace(:final name) => Place(id: 'place-new', name: name),
        null => null,
      },
      district: kadikoy,
      visibility: draft.visibility,
      commentsEnabled: draft.commentsEnabled,
      createdAt: DateTime.now(),
      authorId: testUser.id,
      authorUsername: testUser.username!,
      authorDisplayName: testUser.displayName,
    );
    byUser.putIfAbsent(post.authorUsername, () => []).insert(0, post);
    return post;
  }

  @override
  Future<Post> fetch(String id) async {
    for (final post in byUser.values.expand((posts) => posts)) {
      if (post.id == id) return post;
    }
    throw const PostFailure(PostFailureCode.notFound);
  }

  @override
  Future<PostPage> fetchByUser(String username, {String? cursor}) async {
    listed.add((username: username, cursor: cursor));
    if (listError case final error?) throw error;
    final all = byUser[username] ?? const <Post>[];
    final start = cursor == null ? 0 : int.parse(cursor);
    final end = (start + pageSize).clamp(0, all.length);
    return PostPage(
      items: all.sublist(start, end),
      nextCursor: end < all.length ? '$end' : null,
    );
  }

  /// Places by id, and the posts shared at each, newest first.
  final Map<String, PlaceDetail> placeDetails = {};
  final Map<String, List<Post>> byPlace = {};
  Object? placeError;
  final List<({String placeId, String? cursor})> placeListed = [];

  @override
  Future<PlaceDetail> fetchPlace(String id) async {
    if (placeError case final error?) throw error;
    final place = placeDetails[id];
    if (place == null) {
      throw const PostFailure(PostFailureCode.placeUnavailable);
    }
    return place;
  }

  @override
  Future<PostPage> fetchByPlace(String placeId, {String? cursor}) async {
    placeListed.add((placeId: placeId, cursor: cursor));
    if (listError case final error?) throw error;
    final all = byPlace[placeId] ?? const <Post>[];
    final start = cursor == null ? 0 : int.parse(cursor);
    final end = (start + pageSize).clamp(0, all.length);
    return PostPage(
      items: all.sublist(start, end),
      nextCursor: end < all.length ? '$end' : null,
    );
  }

  @override
  Future<List<Place>> searchPlaces(String query) async {
    placeQueries.add(query);
    if (placesError case final error?) throw error;
    final needle = query.toLowerCase();
    return [
      for (final place in places)
        if (place.name.toLowerCase().contains(needle)) place,
    ];
  }
}

class FakePhotoPicker implements PhotoPicker {
  /// Returned by [pick]; null behaves like the user backing out.
  PickedPhoto? result = PickedPhoto(bytes: tinyPng, name: 'photo.png');
  Object? error;
  final List<PhotoSource> sources = [];

  @override
  Future<PickedPhoto?> pick(PhotoSource source) async {
    sources.add(source);
    if (error case final error?) throw error;
    return result;
  }
}

class FakeVideoPicker implements VideoPicker {
  /// Returned by [pick]; null behaves like the user backing out.
  PickedVideo? result = const PickedVideo(
    path: '/tmp/clip.mov',
    name: 'clip.mov',
    sizeBytes: 5 * 1024 * 1024,
  );
  Object? error;
  final List<PhotoSource> sources = [];

  @override
  Future<PickedVideo?> pick(PhotoSource source) async {
    sources.add(source);
    if (error case final error?) throw error;
    return result;
  }
}

/// Serves the two feeds from lists, newest first.
class FakeFeedRepository implements FeedRepository {
  final Map<FeedKind, List<Post>> feeds = {
    FeedKind.city: [],
    FeedKind.network: [],
  };
  int pageSize = 24;
  Object? error;
  final List<({FeedKind kind, String? cursor})> fetched = [];

  @override
  Future<PostPage> fetch(FeedKind kind, {String? cursor}) async {
    fetched.add((kind: kind, cursor: cursor));
    if (error case final error?) throw error;
    final all = feeds[kind]!;
    final start = cursor == null ? 0 : int.parse(cursor);
    final end = (start + pageSize).clamp(0, all.length);
    return PostPage(
      items: all.sublist(start, end),
      nextCursor: end < all.length ? '$end' : null,
    );
  }
}

/// Keeps likes, comments and shares in memory, like the API would.
class FakeEngagementRepository implements EngagementRepository {
  FakeEngagementRepository([this.posts = const []]);

  /// Posts the fake answers with after a like or a share.
  List<Post> posts;
  final Map<String, List<Comment>> commentsByPost = {};
  Object? likeError;
  Object? commentError;
  Object? shareError;

  /// Runs before a like is saved, e.g. to hold the request open.
  Future<void> Function()? beforeLike;

  final List<({String postId, bool liked})> likes = [];
  final List<({String postId, String text})> added = [];
  final List<String> removed = [];
  final List<({String postId, List<String> recipientIds})> shares = [];

  Post _find(String id) => posts.firstWhere((post) => post.id == id);

  void _replace(Post post) {
    posts = [
      for (final other in posts)
        if (other.id == post.id) post else other,
    ];
  }

  @override
  Future<Post> setLiked(String postId, {required bool liked}) async {
    likes.add((postId: postId, liked: liked));
    await beforeLike?.call();
    if (likeError case final error?) throw error;
    final post = _find(postId);
    final saved = post.copyWith(
      likedByMe: liked,
      likeCount:
          post.likeCount + (liked == post.likedByMe ? 0 : (liked ? 1 : -1)),
    );
    _replace(saved);
    return saved;
  }

  @override
  Future<CommentPage> comments(String postId, {String? cursor}) async {
    if (commentError case final error?) throw error;
    return CommentPage(items: [...?commentsByPost[postId]]);
  }

  @override
  Future<Comment> addComment(String postId, String text) async {
    added.add((postId: postId, text: text));
    if (commentError case final error?) throw error;
    final comment = Comment(
      id: 'comment-${added.length}',
      text: text.trim(),
      createdAt: DateTime.now(),
      authorId: testUser.id,
      authorUsername: testUser.username!,
    );
    commentsByPost.putIfAbsent(postId, () => []).add(comment);
    return comment;
  }

  @override
  Future<void> removeComment(String postId, String commentId) async {
    removed.add(commentId);
    if (commentError case final error?) throw error;
    commentsByPost[postId]?.removeWhere((comment) => comment.id == commentId);
  }

  @override
  Future<Post> share(String postId, List<String> recipientIds) async {
    shares.add((postId: postId, recipientIds: recipientIds));
    if (shareError case final error?) throw error;
    final post = _find(postId);
    final saved = post.copyWith(
      shareCount: post.shareCount + recipientIds.length,
    );
    _replace(saved);
    return saved;
  }
}

const elif = NetworkUser(
  id: 'user-3',
  username: 'elif.lens',
  displayName: 'Elif Demir',
);

/// Keeps connections and requests in memory, like the API would.
class FakeNetworkRepository implements NetworkRepository {
  /// How the signed-in user stands to each user id; unknown ids are `none`.
  final Map<String, ConnectionStanding> states = {};
  List<IncomingRequest> requests = [];
  List<NetworkUser> people = [];
  Object? error;

  final List<String> requested = [];
  final List<String> accepted = [];
  final List<String> removedRequests = [];
  final List<String> disconnected = [];
  final List<String> blocked = [];
  final List<String> unblocked = [];

  @override
  Future<ConnectionStanding> state(String userId) async {
    if (error case final error?) throw error;
    return states[userId] ??
        const ConnectionStanding(NetworkConnectionStatus.none);
  }

  @override
  Future<ConnectionStanding> request(String userId) async {
    requested.add(userId);
    if (error case final error?) throw error;
    return states[userId] = const ConnectionStanding(
      NetworkConnectionStatus.requestSent,
      requestId: 'request-sent',
    );
  }

  @override
  Future<void> accept(String requestId) async {
    accepted.add(requestId);
    if (error case final error?) throw error;
    for (final request in requests.where((r) => r.id == requestId)) {
      people = [...people, request.user];
      states[request.user.id] = const ConnectionStanding(
        NetworkConnectionStatus.connected,
      );
    }
    for (final entry in states.entries.toList()) {
      if (entry.value.requestId == requestId) {
        states[entry.key] = const ConnectionStanding(
          NetworkConnectionStatus.connected,
        );
      }
    }
    requests = [
      for (final request in requests)
        if (request.id != requestId) request,
    ];
  }

  @override
  Future<void> removeRequest(String requestId) async {
    removedRequests.add(requestId);
    if (error case final error?) throw error;
    states.removeWhere((_, state) => state.requestId == requestId);
    requests = [
      for (final request in requests)
        if (request.id != requestId) request,
    ];
  }

  /// Connections of other users, by their id; the signed-in user's own
  /// are [people]. An id that is absent refuses, like a stranger's list.
  final Map<String, List<NetworkUser>> othersPeople = {};

  /// How many people [connectionsOf] returns at a time.
  int pageSize = 30;
  final List<({String userId, String? cursor})> listed = [];

  @override
  Future<ConnectionPage> connectionsOf(String userId, {String? cursor}) async {
    listed.add((userId: userId, cursor: cursor));
    if (error case final error?) throw error;
    final all = userId == testUser.id ? people : othersPeople[userId];
    if (all == null) throw const NetworkFailure(offline: false);
    final start = cursor == null ? 0 : int.parse(cursor);
    final end = start + pageSize;
    return ConnectionPage(
      items: all.skip(start).take(pageSize).toList(),
      nextCursor: end < all.length ? '$end' : null,
    );
  }

  @override
  Future<void> disconnect(String userId) async {
    disconnected.add(userId);
    if (error case final error?) throw error;
    states.remove(userId);
    people = [
      for (final person in people)
        if (person.id != userId) person,
    ];
  }

  @override
  Future<void> block(String userId) async {
    blocked.add(userId);
    if (error case final error?) throw error;
    states[userId] = const ConnectionStanding(
      NetworkConnectionStatus.none,
      blocked: true,
    );
    people = [
      for (final person in people)
        if (person.id != userId) person,
    ];
  }

  @override
  Future<void> unblock(String userId) async {
    unblocked.add(userId);
    if (error case final error?) throw error;
    states.remove(userId);
  }

  @override
  Future<List<IncomingRequest>> incoming() async {
    if (error case final error?) throw error;
    return requests;
  }

  @override
  Future<List<NetworkUser>> connections() async {
    if (error case final error?) throw error;
    return people;
  }
}

/// A text message in the thread `c1` unless told otherwise.
ChatMessage testMessage(
  String id,
  String text, {
  String conversationId = 'c1',
  String senderId = 'user-2',
  DateTime? createdAt,
  ChatMessageType type = ChatMessageType.text,
  Story? story,
}) {
  return ChatMessage(
    id: id,
    conversationId: conversationId,
    senderId: senderId,
    type: type,
    story: story,
    text: text,
    createdAt: createdAt ?? DateTime.now(),
  );
}

/// Keeps conversations in memory, like the API would.
class FakeMessagingRepository implements MessagingRepository {
  List<Conversation> conversations = [];

  /// Messages by conversation id, newest first.
  final Map<String, List<ChatMessage>> threads = {};

  /// The thread [open] returns for a user id; made up when missing.
  final Map<String, Conversation> byUser = {};
  int pageSize = 30;
  Object? error;
  Object? sendError;

  final List<String> opened = [];
  final List<({String conversationId, String text})> sent = [];
  final List<String> read = [];
  final List<String> cleared = [];

  @override
  Future<List<Conversation>> inbox() async {
    if (error case final error?) throw error;
    return List.of(conversations);
  }

  @override
  Future<Conversation> open(String userId) async {
    if (error case final error?) throw error;
    opened.add(userId);
    return byUser[userId] ??
        conversations.where((item) => item.peer.id == userId).firstOrNull ??
        Conversation(
          id: 'new-$userId',
          peer: NetworkUser(id: userId, username: 'defne.kaya'),
        );
  }

  @override
  Future<ChatPage> messages(String conversationId, {String? cursor}) async {
    if (error case final error?) throw error;
    final all = threads[conversationId] ?? const <ChatMessage>[];
    final start = cursor == null ? 0 : int.parse(cursor);
    final end = (start + pageSize).clamp(0, all.length);
    return ChatPage(
      items: all.sublist(start, end),
      nextCursor: end < all.length ? '$end' : null,
    );
  }

  @override
  Future<ChatMessage> send(String conversationId, String text) async {
    if (sendError case final error?) throw error;
    sent.add((conversationId: conversationId, text: text));
    final message = testMessage(
      'sent-${sent.length}',
      text,
      conversationId: conversationId,
      senderId: testUser.id,
    );
    threads[conversationId] = [message, ...?threads[conversationId]];
    return message;
  }

  Presence presenceNow = const Presence();
  Object? presenceError;
  final List<bool> presenceChanges = [];

  @override
  Future<Presence> presence() async => presenceNow;

  @override
  Future<Presence> setPresenceVisible(bool visible) async {
    if (presenceError case final error?) throw error;
    presenceChanges.add(visible);
    return presenceNow = Presence(
      visible: visible,
      online: visible ? presenceNow.online : const [],
    );
  }

  List<Conversation> requestBox = [];
  final List<String> accepted = [];
  final List<({String conversationId, String mediaId, bool viewOnce})>
  sentMedia = [];

  /// What [openOnce] returns; an error when the message was opened before.
  Uint8List onceBytes = Uint8List(0);
  Object? openOnceError;
  final List<String> openedOnce = [];

  @override
  Future<List<Conversation>> requests() async {
    if (error case final error?) throw error;
    return List.of(requestBox);
  }

  @override
  Future<void> accept(String conversationId) async {
    if (error case final error?) throw error;
    accepted.add(conversationId);
    requestBox = [
      for (final item in requestBox)
        if (item.id != conversationId) item,
    ];
  }

  @override
  Future<ChatMessage> sendMedia(
    String conversationId,
    String mediaId, {
    bool viewOnce = false,
  }) async {
    if (sendError case final error?) throw error;
    sentMedia.add((
      conversationId: conversationId,
      mediaId: mediaId,
      viewOnce: viewOnce,
    ));
    return ChatMessage(
      id: 'media-${sentMedia.length}',
      conversationId: conversationId,
      senderId: testUser.id,
      type: ChatMessageType.photo,
      viewOnce: viewOnce,
      media: viewOnce
          ? null
          : PostMediaAsset(
              id: mediaId,
              url: 'https://media.test/$mediaId.jpg',
              width: 30,
              height: 40,
            ),
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<Uint8List> openOnce(String conversationId, String messageId) async {
    if (openOnceError case final error?) throw error;
    openedOnce.add(messageId);
    return onceBytes;
  }

  @override
  Future<void> markRead(String conversationId) async {
    read.add(conversationId);
  }

  @override
  Future<void> clear(String conversationId) async {
    if (error case final error?) throw error;
    cleared.add(conversationId);
  }
}

/// Serves notifications from memory, a page at a time.
class FakeNotificationsRepository implements NotificationsRepository {
  List<AppNotification> items = [];
  Object? error;
  int markedRead = 0;

  int pageSize = 30;

  @override
  Future<NotificationPage> list({String? cursor}) async {
    if (error case final error?) throw error;
    final start = cursor == null ? 0 : int.parse(cursor);
    final end = start + pageSize;
    return NotificationPage(
      items: items.skip(start).take(pageSize).toList(),
      nextCursor: end < items.length ? '$end' : null,
    );
  }

  @override
  Future<int> unreadCount() async {
    if (error case final error?) throw error;
    return items.where((item) => !item.read).length;
  }

  @override
  Future<void> markRead() async {
    if (error case final error?) throw error;
    markedRead += 1;
  }

  NotificationPreferences wanted = NotificationPreferences(
    PushTopic.values.toSet(),
  );

  @override
  Future<NotificationPreferences> preferences() async {
    if (error case final error?) throw error;
    return wanted;
  }

  @override
  Future<NotificationPreferences> setPreference(
    PushTopic topic, {
    required bool on,
  }) async {
    if (error case final error?) throw error;
    return wanted = wanted.withTopic(topic, on: on);
  }
}

/// Builds a photo story by Defne unless another author is given.
Story testStory(
  String id, {
  String authorId = 'user-2',
  String authorUsername = 'defne.kaya',
  String? caption,
  Place? place,
  bool seenByMe = false,
  bool video = false,
  int? viewCount,
  DateTime? createdAt,
  bool archived = false,
}) {
  final shared = createdAt ?? DateTime.now();
  return Story(
    id: id,
    caption: caption,
    media: PostMediaAsset(
      id: 'media-$id',
      url: 'https://media.test/$id',
      width: 9,
      height: 16,
      isVideo: video,
      posterUrl: video ? 'https://media.test/$id.jpg' : null,
    ),
    place: place,
    district: kadikoy,
    visibility: PostVisibility.public,
    createdAt: shared,
    expiresAt: shared.add(const Duration(hours: 24)),
    authorId: authorId,
    authorUsername: authorUsername,
    seenByMe: seenByMe,
    viewCount: viewCount,
    archived: archived,
  );
}

/// Keeps the story rail in memory, like the API would.
class FakeStoryRepository implements StoryRepository {
  List<Story> mine = [];
  List<StoryGroup> groups = [];

  Object? railError;
  Object? createError;
  Object? deleteError;

  final List<({StoryDraft draft, String mediaId})> created = [];
  final List<String> seen = [];
  final List<String> deleted = [];

  @override
  Future<StoryRail> rail() async {
    if (railError case final error?) throw error;
    return StoryRail(mine: [...mine], groups: [...groups]);
  }

  @override
  Future<Story> create(StoryDraft draft, {required String mediaId}) async {
    if (createError case final error?) throw error;
    created.add((draft: draft, mediaId: mediaId));
    final story = Story(
      id: 'story-new-${created.length}',
      caption: draft.caption.trim().isEmpty ? null : draft.caption.trim(),
      media: PostMediaAsset(
        id: mediaId,
        url: 'https://media.test/$mediaId',
        width: 9,
        height: 16,
        isVideo: draft.video != null,
      ),
      place: switch (draft.place) {
        ExistingPlace(:final place) => place,
        NewPlace(:final name) => Place(id: 'place-new', name: name),
        null => null,
      },
      district: kadikoy,
      visibility: draft.visibility,
      createdAt: DateTime.now(),
      expiresAt: DateTime.now().add(const Duration(hours: 24)),
      authorId: testUser.id,
      authorUsername: testUser.username!,
      seenByMe: true,
    );
    mine = [...mine, story];
    return story;
  }

  @override
  Future<void> markSeen(String id) async {
    seen.add(id);
  }

  /// Stories that [fetch] finds, by id; anything else has ended.
  final Map<String, Story> running = {};

  @override
  Future<Story> fetch(String id) async {
    final story = running[id];
    if (story == null) throw const PostFailure(PostFailureCode.notFound);
    return story;
  }

  /// Who watched each story, most recent first.
  final Map<String, List<StoryViewer>> watchers = {};
  int viewerPageSize = 30;
  Object? viewersError;

  @override
  Future<StoryViewerPage> viewers(String id, {String? cursor}) async {
    if (viewersError case final error?) throw error;
    final all = watchers[id] ?? const [];
    final start = cursor == null ? 0 : int.parse(cursor);
    final end = (start + viewerPageSize).clamp(0, all.length);
    return StoryViewerPage(
      items: all.sublist(start, end),
      nextCursor: end < all.length ? '$end' : null,
    );
  }

  /// Answers sent; a null text is a heart.
  final List<({String storyId, String? text})> replies = [];
  Object? replyError;

  @override
  Future<void> reply(String id, {String? text}) async {
    if (replyError case final error?) throw error;
    replies.add((storyId: id, text: text));
  }

  @override
  Future<void> delete(String id) async {
    if (deleteError case final error?) throw error;
    deleted.add(id);
    mine = [
      for (final story in mine)
        if (story.id != id) story,
    ];
    kept = [
      for (final story in kept)
        if (story.id != id) story,
    ];
  }

  /// Running stories shown on each person's profile, by username.
  final Map<String, List<Story>> byUsername = {};

  @override
  Future<List<Story>> byUser(String username) async {
    return [...?byUsername[username]];
  }

  /// The archive, most recently archived first.
  List<Story> kept = [];
  int archiveLimit = 10;
  Object? archiveError;
  Object? archiveChangeError;
  final List<String> archived = [];
  final List<String> unarchived = [];

  @override
  Future<StoryArchive> archive() async {
    if (archiveError case final error?) throw error;
    return StoryArchive(items: [...kept], limit: archiveLimit);
  }

  @override
  Future<void> addToArchive(String id) async {
    if (archiveChangeError case final error?) throw error;
    archived.add(id);
    final story = mine.firstWhere((story) => story.id == id);
    mine = [
      for (final item in mine) item.id == id ? item.withArchived(true) : item,
    ];
    kept = [story.withArchived(true), ...kept].take(archiveLimit).toList();
  }

  @override
  Future<void> removeFromArchive(String id) async {
    if (archiveChangeError case final error?) throw error;
    unarchived.add(id);
    kept = [
      for (final story in kept)
        if (story.id != id) story,
    ];
    mine = [
      for (final item in mine) item.id == id ? item.withArchived(false) : item,
    ];
  }
}

/// A socket the test pushes events through.
class FakeMessagingSocket implements MessagingSocket {
  final StreamController<MessagingEvent> _controller =
      StreamController<MessagingEvent>.broadcast();

  @override
  Stream<MessagingEvent> get events => _controller.stream;

  void push(MessagingEvent event) => _controller.add(event);
}

/// Overrides for the feed, engagement, network and messaging features, which every
/// screen behind sign-in reaches. Pass a fake to inspect or prepare it.
/// Answers searches from fixed results and records what was asked.
class FakeSearchRepository implements SearchRepository {
  /// Returned by a search of each kind; `all` when a kind has none of its own.
  final Map<SearchKind, SearchResults> results = {};

  /// The next pages, by cursor.
  final Map<String, SearchResults> pages = {};
  Object? error;

  /// Runs before a search answers, e.g. to hold the request open.
  Future<void> Function(String query)? beforeSearch;

  final List<({String query, SearchKind kind, String? cursor})> searches = [];

  @override
  Future<SearchResults> search(
    String query, {
    SearchKind kind = SearchKind.all,
    String? cursor,
  }) async {
    searches.add((query: query, kind: kind, cursor: cursor));
    await beforeSearch?.call(query);
    if (error case final error?) throw error;
    if (cursor != null) return pages[cursor] ?? const SearchResults();
    return results[kind] ?? const SearchResults();
  }
}

List<Override> socialOverrides({
  FakeFeedRepository? feed,
  FakeEngagementRepository? engagement,
  FakeNetworkRepository? network,
  FakeMessagingRepository? messaging,
  FakeMessagingSocket? socket,
  FakeNotificationsRepository? notifications,
  FakeStoryRepository? stories,
  FakeSearchRepository? search,
}) {
  return [
    feedRepositoryProvider.overrideWithValue(feed ?? FakeFeedRepository()),
    engagementRepositoryProvider.overrideWithValue(
      engagement ?? FakeEngagementRepository(),
    ),
    networkRepositoryProvider.overrideWithValue(
      network ?? FakeNetworkRepository(),
    ),
    messagingRepositoryProvider.overrideWithValue(
      messaging ?? FakeMessagingRepository(),
    ),
    messagingSocketProvider.overrideWithValue(socket ?? FakeMessagingSocket()),
    notificationsRepositoryProvider.overrideWithValue(
      notifications ?? FakeNotificationsRepository(),
    ),
    storyRepositoryProvider.overrideWithValue(stories ?? FakeStoryRepository()),
    searchRepositoryProvider.overrideWithValue(
      search ?? FakeSearchRepository(),
    ),
  ];
}
