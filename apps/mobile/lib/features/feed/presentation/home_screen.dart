import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/azurea_tokens.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/sheet_header.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/session_controller.dart';
import '../../location/presentation/location_messages.dart';
import '../../notifications/presentation/notifications_controllers.dart';
import '../../notifications/presentation/notifications_sheet.dart';
import '../../posts/domain/post.dart';
import '../../posts/domain/post_failure.dart';
import '../../posts/presentation/post_controllers.dart';
import '../../posts/presentation/post_messages.dart';
import '../../profile/presentation/my_profile_controller.dart';
import '../../profile/presentation/widgets/profile_sections.dart';
import '../../stories/presentation/story_controllers.dart';
import '../../stories/presentation/widgets/story_rail.dart';
import '../data/feed_repository.dart';
import 'feed_controller.dart';
import 'widgets/feed_post_card.dart';
import 'widgets/main_nav.dart';

/// Where the app opens: Kent Duvarı and the Network feed, side by side.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _createPost(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final post = await context.push<Post>(AppRoutes.postCreate);
    if (post == null) return;
    // The new post belongs at the top of the wall and on the profile.
    ref.invalidate(feedProvider(FeedKind.city));
    ref.invalidate(userPostsProvider(post.authorUsername));
    ref.invalidate(myProfileProvider);
    messenger.showSnackBar(SnackBar(content: Text(l10n.createPostSuccess)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final user = ref.watch(sessionControllerProvider).value;
    final unread = ref.watch(unreadNotificationsProvider);

    return DefaultTabController(
      length: FeedKind.values.length,
      child: Scaffold(
        extendBody: true,
        appBar: AppBar(
          titleSpacing: AppSpacing.pageMargin,
          title: ProfileAppBarTitle(
            username: l10n.appTitle,
            district: user?.district,
          ),
          actions: [
            AppIconButton(
              icon: Icons.search,
              label: l10n.searchOpen,
              onPressed: () => context.push(AppRoutes.search),
            ),
            AppIconButton(
              icon: Icons.add_box_outlined,
              label: l10n.createPostOpen,
              onPressed: () => _createPost(context, ref),
            ),
            AppIconButton(
              icon: Icons.favorite_border,
              label: l10n.feedNotifications,
              showDot: unread > 0,
              onPressed: () => showNotificationsSheet(context),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.feedTabCity),
              Tab(text: l10n.feedTabNetwork),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _Feed(
              kind: FeedKind.city,
              emptyIcon: Icons.location_city_outlined,
              emptyTitle: l10n.feedCityEmptyTitle,
              emptyBody: l10n.feedCityEmptyBody(switch (user?.district) {
                final district? => districtLabel(l10n, district),
                null => '',
              }),
            ),
            _Feed(
              kind: FeedKind.network,
              emptyIcon: Icons.group_outlined,
              emptyTitle: l10n.feedNetworkEmptyTitle,
              emptyBody: l10n.feedNetworkEmptyBody,
            ),
          ],
        ),
        bottomNavigationBar: const MainNav(current: AppNavDestination.home),
      ),
    );
  }
}

class _Feed extends ConsumerWidget {
  const _Feed({
    required this.kind,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptyBody,
  });

  final FeedKind kind;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptyBody;

  /// How close to the end the next page is asked for.
  static const double _loadMoreDistance = 800;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final provider = feedProvider(kind);
    final state = ref.watch(provider);
    final feed = state.value;

    Future<void> refresh() async {
      try {
        ref.invalidate(provider);
        ref.invalidate(storyRailProvider);
        await ref.read(provider.future);
      } on Object {
        // The error state explains it.
      }
    }

    if (feed == null) {
      if (state.hasError && !state.isLoading) {
        final error = state.error;
        return SheetMessage(
          icon: Icons.cloud_off_outlined,
          title: l10n.feedLoadError,
          body: postFailureMessage(
            l10n,
            error is PostFailure
                ? error
                : const PostFailure(PostFailureCode.unknown),
          ),
          action: TextButton(
            onPressed: () => ref.invalidate(provider),
            child: Text(l10n.locationRetry),
          ),
        );
      }
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: refresh,
      child: feed.items.isEmpty
          // Scrollable, so that an empty feed can still be pulled.
          ? LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: SizedBox(
                  height: constraints.maxHeight,
                  child: Column(
                    children: [
                      const StoryRailSection(),
                      Expanded(
                        child: SheetMessage(
                          icon: emptyIcon,
                          title: emptyTitle,
                          body: emptyBody,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification.metrics.extentAfter < _loadMoreDistance &&
                    feed.hasMore &&
                    !feed.loadingMore &&
                    !feed.loadMoreFailed) {
                  ref.read(provider.notifier).loadMore();
                }
                return false;
              },
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                // The story rail, the posts, then the footer.
                itemCount: feed.items.length + 2,
                separatorBuilder: (context, index) => index == 0
                    ? const SizedBox.shrink()
                    : Divider(height: 1, color: theme.azurea.hairline),
                itemBuilder: (context, index) {
                  if (index == 0) return const StoryRailSection();
                  index -= 1;
                  if (index < feed.items.length) {
                    final post = feed.items[index];
                    return FeedPostCard(key: ValueKey(post.id), post: post);
                  }
                  if (feed.loadingMore) {
                    return const Padding(
                      padding: EdgeInsets.all(AppSpacing.xl),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (feed.loadMoreFailed) {
                    return Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        children: [
                          Text(l10n.feedLoadMoreError),
                          TextButton(
                            onPressed: ref.read(provider.notifier).loadMore,
                            child: Text(l10n.locationRetry),
                          ),
                        ],
                      ),
                    );
                  }
                  // Room for the raised button of the navigation bar.
                  return const SizedBox(height: AppBottomNav.rise);
                },
              ),
            ),
    );
  }
}
