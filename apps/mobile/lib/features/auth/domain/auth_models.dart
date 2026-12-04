import '../../location/domain/district.dart';

/// The signed-in user's own account.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.phone,
    required this.accountType,
    this.username,
    this.displayName,
    this.bio,
    this.avatarUrl,
    this.district,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id'] as String,
      phone: json['phone'] as String,
      accountType: json['accountType'] as String,
      username: json['username'] as String?,
      displayName: json['displayName'] as String?,
      bio: json['bio'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      district: switch (json['district']) {
        final Map<String, dynamic> district => District.fromJson(district),
        _ => null,
      },
    );
  }

  final String id;

  /// E.164, e.g. +905321234567.
  final String phone;

  /// `individual` or `corporate`.
  final String accountType;

  /// Null until the user has set up their profile.
  final String? username;
  final String? displayName;
  final String? bio;

  /// Null when the user has no profile photo.
  final String? avatarUrl;

  /// Null until the user's district has been determined.
  final District? district;

  AuthUser withDistrict(District district) => AuthUser(
    id: id,
    phone: phone,
    accountType: accountType,
    username: username,
    displayName: displayName,
    bio: bio,
    avatarUrl: avatarUrl,
    district: district,
  );

  /// This user with the username, display name, bio and photo of [other].
  AuthUser withProfileOf(AuthUser other) => AuthUser(
    id: id,
    phone: phone,
    accountType: accountType,
    username: other.username,
    displayName: other.displayName,
    bio: other.bio,
    avatarUrl: other.avatarUrl,
    district: district,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'phone': phone,
    'accountType': accountType,
    'username': username,
    'displayName': displayName,
    'bio': bio,
    'avatarUrl': avatarUrl,
    'district': district?.toJson(),
  };
}

class AuthTokens {
  const AuthTokens({required this.accessToken, required this.refreshToken});

  factory AuthTokens.fromJson(Map<String, dynamic> json) {
    return AuthTokens(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
    );
  }

  final String accessToken;
  final String refreshToken;

  Map<String, dynamic> toJson() => {
    'accessToken': accessToken,
    'refreshToken': refreshToken,
  };
}

/// What is kept on the device between launches.
class StoredSession {
  const StoredSession({required this.tokens, required this.user});

  factory StoredSession.fromJson(Map<String, dynamic> json) {
    return StoredSession(
      tokens: AuthTokens.fromJson(json['tokens'] as Map<String, dynamic>),
      user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  final AuthTokens tokens;
  final AuthUser user;

  StoredSession withTokens(AuthTokens tokens) =>
      StoredSession(tokens: tokens, user: user);

  StoredSession withUser(AuthUser user) =>
      StoredSession(tokens: tokens, user: user);

  Map<String, dynamic> toJson() => {
    'tokens': tokens.toJson(),
    'user': user.toJson(),
  };
}

/// Result of asking for a verification code.
class OtpChallenge {
  const OtpChallenge({required this.phone, required this.resendInSeconds});

  /// E.164 number the code was sent to.
  final String phone;

  /// How long to wait before another code can be requested.
  final int resendInSeconds;
}
