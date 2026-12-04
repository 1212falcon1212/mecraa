import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/media/media_image.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../l10n/app_localizations.dart';
import '../../feed/data/feed_repository.dart';
import '../../feed/presentation/feed_controller.dart';
import '../../network/data/network_repository.dart';
import '../../network/domain/connection.dart';
import '../../network/presentation/connection_action.dart';
import '../../network/presentation/network_controllers.dart';
import '../../posts/presentation/post_controllers.dart';
import '../../posts/presentation/widgets/user_post_grid.dart';
import '../domain/profile.dart';
import '../domain/profile_failure.dart';
import 'my_profile_controller.dart';
import 'profile_messages.dart';
import 'user_profile_controller.dart';
import 'widgets/profile_sections.dart';

/// Another user's profile. Messaging and stories join this screen with
/// their own features.
class UserProfileScreen extends ConsumerWidget {
  const UserProfileScreen({super.key, required this.username});

  /// Normalized (lower case) username.
  final String username;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = userProfileProvider(username);
    final state = ref.watch(provider);
    final profile = state.value;
    final blocked =
        profile != null &&
        (ref.watch(connectionStateProvider(profile.id)).value?.blocked ??
            false);

    Future<void> refresh() async {
      try {
        ref.invalidate(provider);
        ref.invalidate(userPostsProvider(username));
        await ref.read(provider.future);
      } on Object {
        // The error state explains it.
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: ProfileAppBarTitle(
          username: profile?.username ?? username,
          district: profile?.district,
        ),
        actions: [
          if (profile != null)
            PopupMenuButton<void>(
              tooltip: l10n.profileMoreOptions,
              itemBuilder: (context) => [
                PopupMenuItem(
                  onTap: () => _setBlocked(context, ref, profile, !blocked),
                  child: Text(blocked ? l10n.unblockUser : l10n.blockUser),
                ),
              ],
            ),
        ],
      ),
      body: SafeArea(
        child: switch (state) {
          // A profile that loaded once stays up while it is refreshed.
          _ when profile != null && blocked => _Blocked(
            onUnblock: () => _setBlocked(context, ref, profile, false),
          ),
          _ when profile != null => RefreshIndicator(
            onRefresh: refresh,
            child: _Profile(
              profile: profile,
              refreshFailed: state.hasError && !state.isLoading,
              onRetry: () => ref.invalidate(provider),
            ),
          ),
          AsyncError(:final error) when !state.isLoading => _Problem(
            failure: error is ProfileFailure
                ? error
                : const ProfileFailure(ProfileFailureCode.unknown),
            onRetry: () => ref.invalidate(provider),
          ),
          _ => Center(
            child: CircularProgressIndicator(
              semanticsLabel: l10n.healthChecking,
            ),
          ),
        },
      ),
    );
  }
}

/// Blocks or unblocks [profile], asking first before a block.
Future<void> _setBlocked(
  BuildContext context,
  WidgetRef ref,
  PublicProfile profile,
  bool block,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final repository = ref.read(networkRepositoryProvider);
  final username = profile.username;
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
    if (confirmed != true) return;
  }
  try {
    if (block) {
      await repository.block(profile.id);
    } else {
      await repository.unblock(profile.id);
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(block ? l10n.blockDone(username) : l10n.unblockDone),
      ),
    );
  } on NetworkFailure {
    messenger.showSnackBar(SnackBar(content: Text(l10n.connectionError)));
  }
  if (!context.mounted) return;
  // A block changes what both see of each other everywhere.
  ref.invalidate(connectionStateProvider(profile.id));
  ref.invalidate(userProfileProvider(username));
  ref.invalidate(userPostsProvider(username));
  ref.invalidate(feedProvider(FeedKind.city));
  ref.invalidate(feedProvider(FeedKind.network));
  ref.invalidate(connectionsProvider);
  ref.invalidate(incomingRequestsProvider);
  ref.invalidate(myProfileProvider);
}

/// Shown in place of the profile of someone the user has blocked.
class _Blocked extends StatelessWidget {
  const _Blocked({required this.onUnblock});

  final VoidCallback onUnblock;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.section),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: [
            Icon(
              Icons.block,
              size: AppSpacing.section,
              color: scheme.onSurfaceVariant,
            ),
            Text(
              l10n.blockedTitle,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            Text(
              l10n.blockedBody,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            OutlinedButton(onPressed: onUnblock, child: Text(l10n.unblockUser)),
          ],
        ),
      ),
    );
  }
}

class _Profile extends ConsumerWidget {
  const _Profile({
    required this.profile,
    required this.refreshFailed,
    required this.onRetry,
  });

  final PublicProfile profile;
  final bool refreshFailed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final username = profile.username;
    final avatar = switch (profile.avatarUrl) {
      final url? => ref.watch(mediaImageResolverProvider)(url),
      null => null,
    };

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        if (refreshFailed)
          ProfileLoadErrorBanner(
            message: l10n.userProfileRefreshError,
            onRetry: onRetry,
          ),
        ProfileHero(
          name: profile.displayName ?? username,
          avatar: avatar,
          stats: profile.stats,
          action: ConnectionAction(userId: profile.id, username: username),
        ),
        ProfileBio(displayName: profile.displayName, bio: profile.bio),
        ProfileTabs(
          posts: UserPostGrid(
            username: username,
            empty: ProfileEmptyState(
              icon: Icons.grid_on,
              title: l10n.profilePostsEmptyTitle,
              body: l10n.userProfilePostsEmptyBody(username),
            ),
          ),
          videos: (
            title: l10n.profileVideosEmptyTitle,
            body: l10n.userProfileVideosEmptyBody(username),
          ),
          tagged: (
            title: l10n.profileTaggedEmptyTitle,
            body: l10n.userProfileTaggedEmptyBody(username),
          ),
        ),
      ],
    );
  }
}

/// Shown instead of the profile when it could not be loaded at all.
class _Problem extends StatelessWidget {
  const _Problem({required this.failure, required this.onRetry});

  final ProfileFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final notFound = failure.code == ProfileFailureCode.userNotFound;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.section),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: [
            Icon(
              notFound ? Icons.person_off_outlined : Icons.cloud_off_outlined,
              size: AppSpacing.section,
              color: scheme.onSurfaceVariant,
            ),
            Text(
              notFound
                  ? l10n.userProfileNotFoundTitle
                  : l10n.userProfileLoadError,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            Text(
              notFound
                  ? l10n.userProfileNotFoundBody
                  : profileFailureMessage(l10n, failure),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            // Asking again does not make a missing user appear.
            if (!notFound)
              TextButton(onPressed: onRetry, child: Text(l10n.locationRetry)),
          ],
        ),
      ),
    );
  }
}
