import '../../../core/widgets/connection_button.dart';

/// Someone in a list of people: a connection or whoever sent a request.
class NetworkUser {
  const NetworkUser({
    required this.id,
    required this.username,
    this.displayName,
    this.avatarUrl,
  });

  factory NetworkUser.fromJson(Map<String, dynamic> json) {
    return NetworkUser(
      id: json['id'] as String,
      username: json['username'] as String,
      displayName: json['displayName'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
    );
  }

  final String id;
  final String username;
  final String? displayName;
  final String? avatarUrl;
}

/// How the signed-in user and another user stand to each other.
class ConnectionStanding {
  const ConnectionStanding(this.status, {this.requestId});

  factory ConnectionStanding.fromJson(Map<String, dynamic> json) {
    return ConnectionStanding(switch (json['status']) {
      'pending_sent' => NetworkConnectionStatus.requestSent,
      'pending_received' => NetworkConnectionStatus.requestReceived,
      'connected' => NetworkConnectionStatus.connected,
      _ => NetworkConnectionStatus.none,
    }, requestId: json['requestId'] as String?);
  }

  final NetworkConnectionStatus status;

  /// The open request while one is pending.
  final String? requestId;
}

/// A connection request waiting for the signed-in user's answer.
class IncomingRequest {
  const IncomingRequest({
    required this.id,
    required this.user,
    required this.createdAt,
  });

  factory IncomingRequest.fromJson(Map<String, dynamic> json) {
    return IncomingRequest(
      id: json['id'] as String,
      user: NetworkUser.fromJson(json['user'] as Map<String, dynamic>),
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  final String id;
  final NetworkUser user;
  final DateTime createdAt;
}

/// A network request that did not succeed.
class NetworkFailure implements Exception {
  const NetworkFailure({required this.offline});

  /// True when the API could not be reached at all.
  final bool offline;

  @override
  String toString() => 'NetworkFailure(offline: $offline)';
}
