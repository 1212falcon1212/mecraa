import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/time_ago.dart';
import '../../../core/media/media_image.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/azurea_tokens.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/card_avatar.dart';
import '../../../core/widgets/sheet_header.dart';
import '../../../l10n/app_localizations.dart';
import '../../feed/data/feed_repository.dart';
import '../../feed/presentation/feed_controller.dart';
import '../../network/data/network_repository.dart';
import '../../network/domain/connection.dart';
import '../../network/presentation/network_controllers.dart';
import '../../profile/presentation/my_profile_controller.dart';
import '../domain/app_notification.dart';
import 'notification_settings_sheet.dart';
import 'notifications_controllers.dart';

/// How close to the end of the list the next page is asked for.
const double _loadMoreDistance = 400;

/// Opens the notification centre.
Future<void> showNotificationsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => const FractionallySizedBox(
      heightFactor: listSheetHeightFactor,
      child: NotificationsSheet(),
    ),
  );
}

class NotificationsSheet extends ConsumerStatefulWidget {
  const NotificationsSheet({super.key});

  @override
  ConsumerState<NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends ConsumerState<NotificationsSheet> {
  /// Requests being answered right now.
  final Set<String> _busy = {};

  Future<void> _answer(
    AppNotification notification, {
    required bool accept,
  }) async {
    final requestId = notification.requestId;
    if (requestId == null) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy.add(notification.id));
    try {
      final repository = ref.read(networkRepositoryProvider);
      accept
          ? await repository.accept(requestId)
          : await repository.removeRequest(requestId);
      if (!mounted) return;
      ref.read(notificationsProvider.notifier).remove(notification.id);
      ref.invalidate(incomingRequestsProvider);
      if (accept) {
        // A new connection changes the Network feed and the counter.
        ref.invalidate(feedProvider(FeedKind.network));
        ref.invalidate(connectionsProvider);
        ref.invalidate(myProfileProvider);
      }
    } on NetworkFailure {
      messenger.showSnackBar(SnackBar(content: Text(l10n.connectionError)));
    } finally {
      if (mounted) setState(() => _busy.remove(notification.id));
    }
  }

  void _open(AppNotification notification) {
    final postId = notification.postId;
    final route = switch (notification.kind) {
      NotificationKind.like ||
      NotificationKind.comment ||
      NotificationKind.share when postId != null => AppRoutes.post(postId),
      _ => AppRoutes.userProfile(notification.actor.username),
    };
    Navigator.of(context).pop();
    context.push(route);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final notifications = ref.watch(notificationsProvider);
    final current = notifications.value;

    final Widget body;
    if (current == null) {
      body = notifications.hasError
          ? SheetMessage(
              icon: Icons.cloud_off_outlined,
              title: l10n.notificationsLoadError,
              action: TextButton(
                onPressed: () => ref.invalidate(notificationsProvider),
                child: Text(l10n.locationRetry),
              ),
            )
          : const Center(child: CircularProgressIndicator());
    } else if (current.items.isEmpty) {
      body = SheetMessage(
        icon: Icons.notifications_none,
        title: l10n.notificationsEmpty,
      );
    } else {
      body = NotificationListener<ScrollNotification>(
        onNotification: (scroll) {
          if (scroll.metrics.extentAfter < _loadMoreDistance) {
            ref.read(notificationsProvider.notifier).loadMore();
          }
          return false;
        },
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          children: [
            for (final item in current.items)
              _NotificationTile(
                notification: item,
                busy: _busy.contains(item.id),
                onOpen: () => _open(item),
                onAnswer: (accept) => _answer(item, accept: accept),
              ),
            if (current.loadingMore)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(
          title: l10n.feedNotifications,
          action: AppIconButton(
            icon: Icons.tune,
            label: l10n.notificationSettings,
            onPressed: () => showNotificationSettings(context),
          ),
        ),
        Divider(height: 1, color: theme.azurea.hairline),
        Expanded(child: body),
      ],
    );
  }
}

class _NotificationTile extends ConsumerWidget {
  const _NotificationTile({
    required this.notification,
    required this.busy,
    required this.onOpen,
    required this.onAnswer,
  });

  final AppNotification notification;
  final bool busy;
  final VoidCallback onOpen;
  final ValueChanged<bool> onAnswer;

  String _action(AppLocalizations l10n) {
    final preview = notification.preview;
    return switch (notification.kind) {
      NotificationKind.connectionRequest => l10n.notificationConnectionRequest,
      NotificationKind.connectionAccepted =>
        l10n.notificationConnectionAccepted,
      NotificationKind.like => l10n.notificationLike,
      NotificationKind.comment when preview != null =>
        l10n.notificationCommentPreview(preview),
      NotificationKind.comment => l10n.notificationComment,
      NotificationKind.share => l10n.notificationShare,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final image = ref.watch(mediaImageResolverProvider);
    final actor = notification.actor;
    final others = notification.actorCount - 1;
    final isRequest =
        notification.kind == NotificationKind.connectionRequest &&
        notification.requestId != null;

    return Material(
      color: notification.read
          ? Colors.transparent
          : theme.colorScheme.surfaceContainerLow,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageMargin,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            spacing: AppSpacing.md,
            children: [
              CardAvatar(
                name: actor.username,
                image: switch (actor.avatarUrl) {
                  final url? => image(url),
                  null => null,
                },
                semanticLabel: l10n.avatarOf(actor.username),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        style: theme.textTheme.bodyMedium,
                        children: [
                          TextSpan(
                            text: '${actor.username} ',
                            style: theme.textTheme.titleSmall,
                          ),
                          if (others > 0)
                            TextSpan(
                              text: '${l10n.notificationOthers(others)} ',
                            ),
                          TextSpan(text: _action(l10n)),
                        ],
                      ),
                    ),
                    Text(
                      formatTimeAgo(l10n, notification.createdAt),
                      style: theme.azurea.mono,
                    ),
                  ],
                ),
              ),
              if (isRequest) ...[
                FilledButton(
                  onPressed: busy ? null : () => onAnswer(true),
                  child: Text(l10n.connectionAccept),
                ),
                AppIconButton(
                  icon: Icons.close,
                  label: l10n.notificationDecline,
                  onPressed: busy ? null : () => onAnswer(false),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
