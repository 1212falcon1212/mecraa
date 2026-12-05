import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/network/dio_provider.dart';
import '../../auth/data/session_store.dart';
import '../domain/conversation.dart';

/// Live updates about the signed-in user's conversations.
abstract class MessagingSocket {
  /// Connects while it has a listener.
  Stream<MessagingEvent> get events;
}

/// Turns one text frame of the socket into an event; null for anything
/// this version does not know.
MessagingEvent? parseMessagingEvent(String frame) {
  final Object? decoded;
  try {
    decoded = jsonDecode(frame);
  } on FormatException {
    return null;
  }
  if (decoded is! Map<String, dynamic>) return null;
  switch (decoded['type']) {
    case 'ready':
      return const MessagingConnected();
    case 'conversation':
      final conversation = decoded['conversation'];
      final message = decoded['message'];
      if (conversation is! Map<String, dynamic>) return null;
      return ConversationChanged(
        Conversation.fromJson(conversation),
        message is Map<String, dynamic> ? ChatMessage.fromJson(message) : null,
      );
    case 'presence':
      final userId = decoded['userId'];
      final online = decoded['online'];
      if (userId is! String || online is! bool) return null;
      return PresenceChanged(userId, online: online);
    case 'notification':
      final unreadCount = decoded['unreadCount'];
      if (unreadCount is! int) return null;
      return NotificationsChanged(unreadCount);
  }
  return null;
}

/// The API's WebSocket, kept open for as long as someone listens: it comes
/// back by itself after the connection drops.
class ApiMessagingSocket implements MessagingSocket {
  ApiMessagingSocket({
    required this._accessToken,
    required this._refreshSession,
    Uri? url,
  }) : _url = url ?? socketUrl(Env.apiBaseUrl);

  /// The API closes the socket with this code when the token is not valid.
  static const int unauthorized = 4401;
  static const Duration _firstRetry = Duration(seconds: 1);
  static const Duration _longestRetry = Duration(seconds: 30);
  static const Duration _ping = Duration(seconds: 20);

  /// Null when nobody is signed in.
  final Future<String?> Function() _accessToken;

  /// Makes an authenticated request, which renews an expired token.
  final Future<void> Function() _refreshSession;
  final Uri _url;

  late final StreamController<MessagingEvent> _controller =
      StreamController<MessagingEvent>.broadcast(
        onListen: _start,
        onCancel: _stop,
      );
  WebSocket? _socket;
  Timer? _retry;
  bool _running = false;
  Duration _delay = _firstRetry;

  static Uri socketUrl(String apiBaseUrl) {
    final api = Uri.parse(apiBaseUrl);
    return api.replace(
      scheme: api.scheme == 'https' ? 'wss' : 'ws',
      path: '/ws',
    );
  }

  @override
  Stream<MessagingEvent> get events => _controller.stream;

  void _start() {
    _running = true;
    unawaited(_connect());
  }

  void _stop() {
    _running = false;
    _retry?.cancel();
    unawaited(_socket?.close());
    _socket = null;
  }

  Future<void> _connect() async {
    if (!_running) return;
    var rejected = false;
    try {
      final token = await _accessToken();
      if (token == null) {
        _again();
        return;
      }
      final socket = await WebSocket.connect(
        _url.toString(),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (!_running) {
        unawaited(socket.close());
        return;
      }
      socket.pingInterval = _ping;
      _socket = socket;
      await for (final frame in socket) {
        if (frame is! String) continue;
        final event = parseMessagingEvent(frame);
        if (event == null) continue;
        if (event is MessagingConnected) _delay = _firstRetry;
        if (_running) _controller.add(event);
      }
      rejected = socket.closeCode == unauthorized;
    } on Object {
      // Offline or the server is away; try again below.
    }
    _socket = null;
    if (!_running) return;
    if (rejected) {
      try {
        await _refreshSession();
      } on Object {
        // Still signed out or offline; the next attempt finds out.
      }
    }
    _again();
  }

  void _again() {
    if (!_running) return;
    _retry?.cancel();
    _retry = Timer(_delay, () => unawaited(_connect()));
    _delay = Duration(
      milliseconds: min(
        _delay.inMilliseconds * 2,
        _longestRetry.inMilliseconds,
      ),
    );
  }
}

final messagingSocketProvider = Provider<MessagingSocket>((ref) {
  final store = ref.watch(sessionStoreProvider);
  final dio = ref.watch(dioProvider);
  return ApiMessagingSocket(
    accessToken: () async => (await store.read())?.tokens.accessToken,
    refreshSession: () => dio.get<void>('/users/me'),
  );
});
