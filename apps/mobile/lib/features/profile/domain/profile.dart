import '../../auth/domain/auth_models.dart';
import '../../location/domain/district.dart';

/// Counters shown on a profile.
class ProfileStats {
  const ProfileStats({
    required this.engagementScore,
    required this.postCount,
    required this.networkCount,
  });

  factory ProfileStats.fromJson(Map<String, dynamic> json) {
    return ProfileStats(
      engagementScore: (json['engagementScore'] as num).toInt(),
      postCount: (json['postCount'] as num).toInt(),
      networkCount: (json['networkCount'] as num).toInt(),
    );
  }

  static const ProfileStats zero = ProfileStats(
    engagementScore: 0,
    postCount: 0,
    networkCount: 0,
  );

  final int engagementScore;
  final int postCount;
  final int networkCount;
}

/// The signed-in user's profile as the API returns it.
class MyProfile {
  const MyProfile({required this.user, required this.stats});

  factory MyProfile.fromJson(Map<String, dynamic> json) {
    return MyProfile(
      user: AuthUser.fromJson(json),
      stats: ProfileStats.fromJson(json['stats'] as Map<String, dynamic>),
    );
  }

  final AuthUser user;
  final ProfileStats stats;
}

/// Another user's profile: only what any signed-in user may see.
class PublicProfile {
  const PublicProfile({
    required this.id,
    required this.username,
    required this.stats,
    this.displayName,
    this.bio,
    this.avatarUrl,
    this.district,
  });

  factory PublicProfile.fromJson(Map<String, dynamic> json) {
    final district = json['district'];
    return PublicProfile(
      id: json['id'] as String,
      username: json['username'] as String,
      displayName: json['displayName'] as String?,
      bio: json['bio'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      district: district == null
          ? null
          : District.fromJson(district as Map<String, dynamic>),
      stats: ProfileStats.fromJson(json['stats'] as Map<String, dynamic>),
    );
  }

  final String id;
  final String username;
  final String? displayName;
  final String? bio;
  final String? avatarUrl;
  final District? district;
  final ProfileStats stats;
}

enum UsernameStatus { available, invalid, reserved, taken }

/// Client-side copy of the username rules (see `username.ts` on the
/// backend), so obvious mistakes are caught before asking the API.
abstract final class UsernameRules {
  static const int minLength = 3;
  static const int maxLength = 30;

  static final RegExp _pattern = RegExp(
    r'^(?!\.)(?!.*\.\.)[a-z0-9._]{3,30}(?<!\.)$',
  );

  static String normalize(String input) => input.trim().toLowerCase();

  static bool isValid(String username) => _pattern.hasMatch(username);
}

abstract final class ProfileLimits {
  static const int displayNameMaxLength = 50;
  static const int bioMaxLength = 150;
  static const int emailMaxLength = 254;
}

/// Catches obvious mistakes; the API decides what an address is.
abstract final class EmailRules {
  static final RegExp _pattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String normalize(String input) => input.trim().toLowerCase();

  static bool isValid(String email) =>
      email.length <= ProfileLimits.emailMaxLength && _pattern.hasMatch(email);
}
