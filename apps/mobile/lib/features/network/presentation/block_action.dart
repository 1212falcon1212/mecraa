import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../feed/data/feed_repository.dart';
import '../../feed/presentation/feed_controller.dart';
import '../../posts/presentation/post_controllers.dart';
import '../../profile/presentation/my_profile_controller.dart';
import '../../profile/presentation/user_profile_controller.dart';
import '../data/network_repository.dart';
import '../domain/connection.dart';
import 'network_controllers.dart';

/// Blocks or unblocks a user, asking first before a block. Returns whether
/// it went through.
Future<bool> setUserBlocked(
  BuildContext context,
  WidgetRef ref, {
  required String userId,
  required String username,
  required bool block,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final repository = ref.read(networkRepositoryProvider);
  if (block) {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.blockConfirmTitle(username)),
        content: Text(l10n.blockConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.connectionCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.blockUser),
          ),
        ],
      ),
    );
    if (confirmed != true) return false;
  }
  var done = true;
  try {
    if (block) {
      await repository.block(userId);
    } else {
      await repository.unblock(userId);
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(block ? l10n.blockDone(username) : l10n.unblockDone),
      ),
    );
  } on NetworkFailure {
    done = false;
    messenger.showSnackBar(SnackBar(content: Text(l10n.connectionError)));
  }
  if (!context.mounted) return done;
  // A block changes what both see of each other everywhere.
  ref.invalidate(connectionStateProvider(userId));
  ref.invalidate(userProfileProvider(username));
  ref.invalidate(userPostsProvider(username));
  ref.invalidate(feedProvider(FeedKind.city));
  ref.invalidate(feedProvider(FeedKind.network));
  ref.invalidate(connectionsProvider);
  ref.invalidate(incomingRequestsProvider);
  ref.invalidate(myProfileProvider);
  return done;
}
