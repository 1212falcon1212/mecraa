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
import '../../profile/presentation/my_profile_controller.dart';
import '../data/network_repository.dart';
import '../domain/connection.dart';
import 'network_controllers.dart';

/// Opens the notifications. For now these are the connection requests
/// waiting for an answer; likes and comments join with notifications.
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

  Future<void> _answer(IncomingRequest request, {required bool accept}) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy.add(request.id));
    try {
      final repository = ref.read(networkRepositoryProvider);
      accept
          ? await repository.accept(request.id)
          : await repository.removeRequest(request.id);
      if (!mounted) return;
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
      if (mounted) setState(() => _busy.remove(request.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final requests = ref.watch(incomingRequestsProvider);
    final image = ref.watch(mediaImageResolverProvider);
    final items = requests.value;

    final Widget body;
    if (items == null) {
      body = requests.hasError
          ? SheetMessage(
              icon: Icons.cloud_off_outlined,
              title: l10n.notificationsLoadError,
              action: TextButton(
                onPressed: () => ref.invalidate(incomingRequestsProvider),
                child: Text(l10n.locationRetry),
              ),
            )
          : const Center(child: CircularProgressIndicator());
    } else if (items.isEmpty) {
      body = SheetMessage(
        icon: Icons.notifications_none,
        title: l10n.notificationsEmpty,
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        children: [
          for (final request in items)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageMargin,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                spacing: AppSpacing.md,
                children: [
                  CardAvatar(
                    name: request.user.username,
                    image: switch (request.user.avatarUrl) {
                      final url? => image(url),
                      null => null,
                    },
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push(
                        AppRoutes.userProfile(request.user.username),
                      );
                    },
                    semanticLabel: l10n.avatarOf(request.user.username),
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
                                text: '${request.user.username} ',
                                style: theme.textTheme.titleSmall,
                              ),
                              TextSpan(
                                text: l10n.notificationConnectionRequest,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          formatTimeAgo(l10n, request.createdAt),
                          style: theme.azurea.mono,
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    onPressed: _busy.contains(request.id)
                        ? null
                        : () => _answer(request, accept: true),
                    child: Text(l10n.connectionAccept),
                  ),
                  AppIconButton(
                    icon: Icons.close,
                    label: l10n.notificationDecline,
                    onPressed: _busy.contains(request.id)
                        ? null
                        : () => _answer(request, accept: false),
                  ),
                ],
              ),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHeader(title: l10n.feedNotifications),
        Divider(height: 1, color: theme.azurea.hairline),
        Expanded(child: body),
      ],
    );
  }
}
