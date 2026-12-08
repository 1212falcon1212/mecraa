import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/media/media_image.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/session_controller.dart';
import '../../feed/data/feed_repository.dart';
import '../../feed/presentation/feed_controller.dart';
import '../../feed/presentation/widgets/main_nav.dart';
import '../../posts/domain/post.dart';
import '../../posts/presentation/post_controllers.dart';
import '../../posts/presentation/widgets/user_post_grid.dart';
import '../../stories/presentation/story_controllers.dart';
import '../../stories/presentation/widgets/profile_stories.dart';
import 'my_profile_controller.dart';
import 'widgets/profile_sections.dart';

/// The signed-in user's own profile.
class MyProfileScreen extends ConsumerStatefulWidget {
  const MyProfileScreen({super.key});

  @override
  ConsumerState<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends ConsumerState<MyProfileScreen> {
  Future<void> _openMenu() async {
    final l10n = AppLocalizations.of(context);
    final action = await showModalBottomSheet<VoidCallback>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.profileEdit),
              onTap: () => Navigator.of(context).pop(_editProfile),
            ),
            // Developer tools never ship in release builds.
            if (kDebugMode)
              ListTile(
                leading: const Icon(Icons.developer_mode_outlined),
                title: Text(l10n.profileMenuDeveloper),
                onTap: () => Navigator.of(context).pop(_openDeveloperScreen),
              ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: Text(l10n.authLogout),
              onTap: () => Navigator.of(context).pop(_signOut),
            ),
          ],
        ),
      ),
    );
    action?.call();
  }

  void _editProfile() => context.push(AppRoutes.profileEdit);

  Future<void> _createPost() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final post = await context.push<Post>(AppRoutes.postCreate);
    if (post == null || !mounted) return;
    // The new post belongs at the top of the grid and in the counter.
    ref.invalidate(userPostsProvider(post.authorUsername));
    ref.invalidate(myProfileProvider);
    ref.invalidate(feedProvider(FeedKind.city));
    messenger.showSnackBar(SnackBar(content: Text(l10n.createPostSuccess)));
  }

  void _openDeveloperScreen() => context.push(AppRoutes.health);

  void _signOut() => ref.read(sessionControllerProvider.notifier).signOut();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final profile = ref.watch(myProfileProvider);
    // The session holds the user; the API adds the counters and refreshes
    // the session's profile fields when it answers.
    final user = ref.watch(sessionControllerProvider).value;
    if (user == null) return const SizedBox.shrink();

    return Scaffold(
      extendBody: true,
      bottomNavigationBar: const MainNav(current: AppNavDestination.profile),
      appBar: AppBar(
        titleSpacing: AppSpacing.pageMargin,
        title: ProfileAppBarTitle(
          username: user.username ?? '',
          district: user.district,
        ),
        actions: [
          AppIconButton(
            icon: Icons.add_box_outlined,
            label: l10n.createPostOpen,
            onPressed: _createPost,
          ),
          AppIconButton(
            icon: Icons.menu,
            label: l10n.profileMenu,
            onPressed: _openMenu,
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            try {
              ref.invalidate(myProfileProvider);
              ref.invalidate(storyRailProvider);
              ref.invalidate(storyArchiveProvider);
              if (user.username case final username?) {
                ref.invalidate(userPostsProvider(username));
              }
              await ref.read(myProfileProvider.future);
            } on Object {
              // The error state below explains it.
            }
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              if (profile.hasError && !profile.isLoading)
                ProfileLoadErrorBanner(
                  message: l10n.profileLoadError,
                  onRetry: () => ref.invalidate(myProfileProvider),
                ),
              ProfileHero(
                name: user.displayName ?? user.username ?? '',
                avatar: switch (user.avatarUrl) {
                  final url? => ref.watch(mediaImageResolverProvider)(url),
                  null => null,
                },
                stats: profile.value?.stats,
                onNetworkTap: () =>
                    context.push(AppRoutes.connections(user.id)),
                action: FilledButton(
                  onPressed: _editProfile,
                  child: Text(l10n.profileEdit),
                ),
              ),
              ProfileBio(displayName: user.displayName, bio: user.bio),
              ProfileStories(username: user.username ?? '', own: true),
              ProfileTabs(
                posts: UserPostGrid(
                  username: user.username ?? '',
                  empty: ProfileEmptyState(
                    icon: Icons.grid_on,
                    title: l10n.profilePostsEmptyTitle,
                    body: l10n.profilePostsEmptyBody,
                  ),
                ),
                videos: (
                  title: l10n.profileVideosEmptyTitle,
                  body: l10n.profileVideosEmptyBody,
                ),
                tagged: (
                  title: l10n.profileTaggedEmptyTitle,
                  body: l10n.profileTaggedEmptyBody,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
