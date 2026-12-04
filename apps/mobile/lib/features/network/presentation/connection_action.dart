import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/connection_button.dart';
import '../../../l10n/app_localizations.dart';
import '../../feed/data/feed_repository.dart';
import '../../feed/presentation/feed_controller.dart';
import '../../posts/presentation/post_controllers.dart';
import '../../profile/presentation/my_profile_controller.dart';
import '../../profile/presentation/user_profile_controller.dart';
import '../data/network_repository.dart';
import '../domain/connection.dart';
import 'network_controllers.dart';

/// The Network button on another user's profile: send or withdraw a
/// request, accept theirs, or end the connection.
class ConnectionAction extends ConsumerStatefulWidget {
  const ConnectionAction({
    super.key,
    required this.userId,
    required this.username,
  });

  final String userId;
  final String username;

  @override
  ConsumerState<ConnectionAction> createState() => _ConnectionActionState();
}

class _ConnectionActionState extends ConsumerState<ConnectionAction> {
  bool _busy = false;

  Future<bool> _confirmDisconnect() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.connectionDisconnectTitle),
        content: Text(l10n.connectionDisconnectBody(widget.username)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.connectionCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.connectionDisconnectConfirm),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _act(ConnectionStanding state) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(networkRepositoryProvider);
    final requestId = state.requestId;
    if (state.status == NetworkConnectionStatus.connected &&
        !await _confirmDisconnect()) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      switch (state.status) {
        case NetworkConnectionStatus.none:
          await repository.request(widget.userId);
        case NetworkConnectionStatus.requestSent when requestId != null:
          await repository.removeRequest(requestId);
        case NetworkConnectionStatus.requestReceived when requestId != null:
          await repository.accept(requestId);
        case NetworkConnectionStatus.connected:
          await repository.disconnect(widget.userId);
        case _:
          break;
      }
    } on NetworkFailure {
      messenger.showSnackBar(SnackBar(content: Text(l10n.connectionError)));
    }
    if (!mounted) return;
    // A connection changes what is visible of this user, and the counters.
    ref.invalidate(connectionStateProvider(widget.userId));
    ref.invalidate(userProfileProvider(widget.username));
    ref.invalidate(userPostsProvider(widget.username));
    ref.invalidate(feedProvider(FeedKind.network));
    ref.invalidate(connectionsProvider);
    ref.invalidate(incomingRequestsProvider);
    ref.invalidate(myProfileProvider);
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(connectionStateProvider(widget.userId)).value;
    return ConnectionButton(
      status: state?.status ?? NetworkConnectionStatus.none,
      // Disabled until it is known what a tap would mean.
      onPressed: state == null || _busy ? null : () => _act(state),
    );
  }
}
