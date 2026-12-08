import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/media/media_image.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/card_avatar.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/session_controller.dart';
import '../../profile/presentation/widgets/profile_sections.dart';
import '../domain/connection.dart';
import 'network_controllers.dart';

/// The people a user is connected to. On one's own list each person can be
/// taken out of the Network.
class ConnectionsScreen extends ConsumerWidget {
  const ConnectionsScreen({super.key, required this.userId});

  /// Whose connections these are.
  final String userId;

  /// How close to the end the next page is asked for.
  static const double _loadMoreDistance = AppSpacing.section * 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = connectionListProvider(userId);
    final state = ref.watch(provider);
    final own = ref.watch(sessionControllerProvider).value?.id == userId;
    final current = state.value;

    final Widget body;
    if (current == null) {
      body = state.hasError
          ? _LoadError(onRetry: () => ref.invalidate(provider))
          : const Center(child: CircularProgressIndicator());
    } else if (current.items.isEmpty) {
      body = ListView(
        children: [
          ProfileEmptyState(
            icon: Icons.people_outline,
            title: l10n.connectionListEmptyTitle,
            body: own
                ? l10n.connectionListEmptyOwn
                : l10n.connectionListEmptyOther,
          ),
        ],
      );
    } else {
      body = NotificationListener<ScrollNotification>(
        onNotification: (scroll) {
          if (scroll.metrics.extentAfter < _loadMoreDistance) {
            ref.read(provider.notifier).loadMore();
          }
          return false;
        },
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          children: [
            for (final person in current.items)
              _ConnectionTile(
                key: ValueKey(person.id),
                ownerId: userId,
                person: person,
                removable: own,
              ),
            if (current.loadingMore)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.connectionListTitle)),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            try {
              ref.invalidate(provider);
              await ref.read(provider.future);
            } on Object {
              // The error state explains it.
            }
          },
          child: body,
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.sm,
        children: [
          Text(
            l10n.connectionListError,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          TextButton(onPressed: onRetry, child: Text(l10n.connectionListRetry)),
        ],
      ),
    );
  }
}

class _ConnectionTile extends ConsumerStatefulWidget {
  const _ConnectionTile({
    super.key,
    required this.ownerId,
    required this.person,
    required this.removable,
  });

  final String ownerId;
  final NetworkUser person;
  final bool removable;

  @override
  ConsumerState<_ConnectionTile> createState() => _ConnectionTileState();
}

class _ConnectionTileState extends ConsumerState<_ConnectionTile> {
  bool _busy = false;

  Future<void> _remove() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final username = widget.person.username;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.connectionDisconnectTitle),
        content: Text(l10n.connectionDisconnectBody(username)),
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
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(connectionListProvider(widget.ownerId).notifier)
          .remove(widget.person.id);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.connectionListRemoved(username))),
      );
    } on NetworkFailure {
      messenger.showSnackBar(SnackBar(content: Text(l10n.connectionError)));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final image = ref.watch(mediaImageResolverProvider);
    final person = widget.person;
    final displayName = person.displayName;

    return InkWell(
      onTap: () => context.push(AppRoutes.userProfile(person.username)),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageMargin,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          spacing: AppSpacing.md,
          children: [
            CardAvatar(
              name: person.username,
              image: switch (person.avatarUrl) {
                final url? => image(url),
                null => null,
              },
              semanticLabel: l10n.avatarOf(person.username),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.username,
                    style: theme.textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (displayName != null && displayName.isNotEmpty)
                    Text(
                      displayName,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            if (widget.removable)
              OutlinedButton(
                onPressed: _busy ? null : _remove,
                child: Text(l10n.connectionListRemove),
              ),
          ],
        ),
      ),
    );
  }
}
