import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/media/media_image.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/connection_button.dart';
import '../../../l10n/app_localizations.dart';
import '../../messaging/presentation/message_action.dart';
import '../../network/presentation/block_action.dart';
import '../../network/presentation/connection_action.dart';
import '../../network/presentation/network_controllers.dart';
import '../../posts/presentation/post_controllers.dart';
import '../../posts/presentation/widgets/user_post_grid.dart';
import '../../stories/presentation/story_controllers.dart';
import '../../stories/presentation/widgets/profile_stories.dart';
import '../domain/profile.dart';
import '../domain/profile_failure.dart';
import 'profile_messages.dart';
import 'user_profile_controller.dart';
import 'widgets/profile_sections.dart';

/// Another user's profile. Stories join this screen with their own
/// feature.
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
        ref.invalidate(userStoriesProvider(username));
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
                  onTap: () => setUserBlocked(
                    context,
                    ref,
                    userId: profile.id,
                    username: profile.username,
                    block: !blocked,
                  ),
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
            onUnblock: () => setUserBlocked(
              context,
              ref,
              userId: profile.id,
              username: profile.username,
              block: false,
            ),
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
    final connected =
        ref.watch(connectionStateProvider(profile.id)).value?.status ==
        NetworkConnectionStatus.connected;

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
          // Only their connections see who someone is connected to.
          onNetworkTap: connected
              ? () => context.push(AppRoutes.connections(profile.id))
              : null,
          action: Row(
            spacing: AppSpacing.sm,
            children: [
              Expanded(
                child: ConnectionAction(userId: profile.id, username: username),
              ),
              Expanded(child: MessageAction(userId: profile.id)),
            ],
          ),
        ),
        ProfileBio(displayName: profile.displayName, bio: profile.bio),
        ProfileStories(username: username, own: false),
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
