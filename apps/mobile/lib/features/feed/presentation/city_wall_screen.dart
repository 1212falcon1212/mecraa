import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/count_format.dart';
import '../../../core/media/media_image.dart';
import '../../../core/media/video_playback.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/azurea_tokens.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/card_avatar.dart';
import '../../../core/widgets/sheet_header.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/session_controller.dart';
import '../../engagement/presentation/comments_sheet.dart';
import '../../engagement/presentation/post_store.dart';
import '../../engagement/presentation/share_sheet.dart';
import '../../posts/domain/post.dart';
import '../../profile/presentation/widgets/profile_sections.dart';
import '../data/feed_repository.dart';
import 'feed_controller.dart';
import 'widgets/main_nav.dart';

/// Kent Duvarı as a full screen stage: one post at a time, swiped
/// vertically. Always dark, whatever the device theme, like a cinema.
class CityWallScreen extends ConsumerStatefulWidget {
  const CityWallScreen({super.key});

  @override
  ConsumerState<CityWallScreen> createState() => _CityWallScreenState();
}

class _CityWallScreenState extends ConsumerState<CityWallScreen> {
  final _pages = PageController();
  int _index = 0;

  /// How many posts before the end the next page is asked for.
  static const int _loadMoreAhead = 3;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int index) {
    _pages.animateToPage(
      index,
      duration: _pageTurn,
      curve: Curves.easeOutCubic,
    );
  }

  static const Duration _pageTurn = Duration(milliseconds: 280);

  @override
  Widget build(BuildContext context) {
    final provider = feedProvider(FeedKind.city);
    final state = ref.watch(provider);
    final feed = state.value;
    final district = ref.watch(sessionControllerProvider).value?.district;

    return Theme(
      data: AppTheme.dark,
      child: Builder(
        builder: (context) {
          final l10n = AppLocalizations.of(context);
          final scheme = Theme.of(context).colorScheme;

          final Widget stage;
          if (feed == null) {
            stage = state.hasError && !state.isLoading
                ? SheetMessage(
                    icon: Icons.cloud_off_outlined,
                    title: l10n.feedLoadError,
                    action: TextButton(
                      onPressed: () => ref.invalidate(provider),
                      child: Text(l10n.locationRetry),
                    ),
                  )
                : const Center(child: CircularProgressIndicator());
          } else if (feed.items.isEmpty) {
            stage = SheetMessage(
              icon: Icons.location_city_outlined,
              title: l10n.feedCityEmptyTitle,
            );
          } else {
            stage = PageView.builder(
              controller: _pages,
              scrollDirection: Axis.vertical,
              itemCount: feed.items.length,
              onPageChanged: (index) {
                setState(() => _index = index);
                if (index >= feed.items.length - _loadMoreAhead) {
                  ref.read(provider.notifier).loadMore();
                }
              },
              itemBuilder: (context, index) => _WallPage(
                key: ValueKey(feed.items[index].id),
                post: feed.items[index],
                index: index,
                total: feed.items.length,
                isCurrent: index == _index,
                onPrevious: index > 0 ? () => _go(index - 1) : null,
                onNext: index < feed.items.length - 1
                    ? () => _go(index + 1)
                    : null,
              ),
            );
          }

          return Scaffold(
            extendBody: true,
            backgroundColor: scheme.surfaceContainerLowest,
            body: Stack(
              fit: StackFit.expand,
              children: [
                stage,
                // Header over the stage.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.pageMargin,
                        vertical: AppSpacing.sm,
                      ),
                      child: ProfileAppBarTitle(
                        username: l10n.appTitle,
                        district: district,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            bottomNavigationBar: const MainNav(
              current: AppNavDestination.cityWall,
            ),
          );
        },
      ),
    );
  }
}

class _WallPage extends ConsumerStatefulWidget {
  const _WallPage({
    super.key,
    required this.post,
    required this.index,
    required this.total,
    required this.isCurrent,
    this.onPrevious,
    this.onNext,
  });

  final Post post;
  final int index;
  final int total;

  /// Whether this is the page on screen; its video plays only then.
  final bool isCurrent;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  ConsumerState<_WallPage> createState() => _WallPageState();
}

class _WallPageState extends ConsumerState<_WallPage> {
  VideoPlayback? _playback;

  static const double _scrimOpacity = 0.7;
  static const double _railWidth = 56;

  @override
  void initState() {
    super.initState();
    final asset = widget.post.media.firstOrNull;
    if (asset != null && asset.isVideo) {
      _playback = VideoPlayback(
        ref.read(videoControllerFactoryProvider),
        asset.url,
      )..addListener(_onPlayback);
      if (widget.isCurrent) _playback!.play();
    }
  }

  @override
  void didUpdateWidget(_WallPage old) {
    super.didUpdateWidget(old);
    if (widget.isCurrent != old.isCurrent) {
      widget.isCurrent ? _playback?.play() : _playback?.pause();
    }
  }

  @override
  void dispose() {
    _playback?.dispose();
    super.dispose();
  }

  void _onPlayback() {
    if (mounted) setState(() {});
  }

  Future<void> _toggleLike(Post post) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final saved = await ref.read(postStoreProvider.notifier).toggleLike(post);
    if (!saved) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.likeError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final tokens = theme.azurea;
    final post = ref.watchPost(widget.post);
    final image = ref.watch(mediaImageResolverProvider);
    final asset = post.media.firstOrNull;
    final playback = _playback;
    final caption = post.text;
    // The scaffold reports the navigation bar as bottom padding.
    final bottom = MediaQuery.paddingOf(context).bottom + AppSpacing.lg;
    final locale = Localizations.localeOf(context).languageCode;

    final Widget background;
    if (asset == null) {
      // A text post is its own picture.
      background = ColoredBox(
        color: scheme.surfaceContainerLow,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.section),
            child: Text(
              caption ?? '',
              style: text.headlineSmall,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    } else {
      final still = asset.imageUrl;
      background = GestureDetector(
        onTap: playback?.toggle,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (still != null)
              Image(
                image: image(still),
                fit: BoxFit.cover,
                semanticLabel: asset.isVideo
                    ? l10n.postVideoDescription(post.authorUsername)
                    : l10n.postPhotoDescription(post.authorUsername),
              ),
            if (playback?.controller case final controller?)
              VideoSurface(controller: controller),
            if (playback?.isLoading ?? false)
              const Center(child: CircularProgressIndicator()),
          ],
        ),
      );
    }

    Widget railAction({
      required IconData icon,
      required String label,
      int? count,
      Color? color,
      VoidCallback? onPressed,
    }) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIconButton(
            icon: icon,
            label: label,
            color: color,
            onPressed: onPressed,
          ),
          if (count != null)
            Text(
              formatCount(count, locale: locale),
              style: tokens.mono.copyWith(color: scheme.onSurface),
            ),
        ],
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        background,
        // Scrims keep the overlays readable on any picture.
        if (asset != null)
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.25, 0.55, 1],
                  colors: [
                    scheme.scrim.withValues(alpha: _scrimOpacity),
                    scheme.scrim.withValues(alpha: 0),
                    scheme.scrim.withValues(alpha: 0),
                    scheme.scrim.withValues(alpha: _scrimOpacity),
                  ],
                ),
              ),
            ),
          ),
        if (playback != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: LinearProgressIndicator(
              value: playback.progress.clamp(0, 1).toDouble(),
              color: tokens.turquoiseAccent,
              backgroundColor: scheme.scrim.withValues(alpha: 0),
            ),
          ),
        Positioned(
          left: AppSpacing.pageMargin,
          right: AppSpacing.sm,
          bottom: bottom,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: AppSpacing.md,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.sm,
                  children: [
                    Row(
                      spacing: AppSpacing.sm,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: ShapeDecoration(
                            color: scheme.surfaceContainerHigh.withValues(
                              alpha: _scrimOpacity,
                            ),
                            shape: AppRadius.full,
                          ),
                          child: Text(
                            switch (asset) {
                              null => l10n.wallFormatText,
                              _ when asset.isVideo => l10n.wallFormatVideo(
                                formatMediaDuration(
                                  asset.duration ?? Duration.zero,
                                ),
                              ),
                              _ => l10n.wallFormatPhoto,
                            },
                            style: tokens.mono.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        Text(
                          l10n.wallCounter(widget.index + 1, widget.total),
                          style: tokens.mono.copyWith(color: scheme.onSurface),
                        ),
                      ],
                    ),
                    Row(
                      spacing: AppSpacing.md,
                      children: [
                        CardAvatar(
                          name: post.authorUsername,
                          image: switch (post.authorAvatarUrl) {
                            final url? => image(url),
                            null => null,
                          },
                          onTap: () => context.push(
                            AppRoutes.userProfile(post.authorUsername),
                          ),
                          semanticLabel: l10n.avatarOf(post.authorUsername),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                post.authorUsername,
                                style: text.titleSmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (post.place case final place?)
                                Semantics(
                                  button: true,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () =>
                                        context.push(AppRoutes.place(place.id)),
                                    child: Row(
                                      spacing: AppSpacing.xs,
                                      children: [
                                        Icon(
                                          Icons.location_on,
                                          size: text.bodySmall?.fontSize,
                                          color: tokens.turquoiseAccent,
                                        ),
                                        Flexible(
                                          child: Text(
                                            place.name,
                                            style: text.bodySmall,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    // A text post already shows its text on the stage.
                    if (asset != null && caption != null && caption.isNotEmpty)
                      Text(
                        caption,
                        style: text.bodyMedium,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              SizedBox(
                width: _railWidth,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.sm,
                  children: [
                    railAction(
                      icon: Icons.keyboard_arrow_up,
                      label: l10n.wallPrevious,
                      onPressed: widget.onPrevious,
                    ),
                    railAction(
                      icon: post.likedByMe
                          ? Icons.favorite
                          : Icons.favorite_border,
                      label: post.likedByMe ? l10n.postUnlike : l10n.postLike,
                      count: post.likeCount,
                      color: post.likedByMe ? tokens.turquoiseAccent : null,
                      onPressed: () => _toggleLike(post),
                    ),
                    railAction(
                      icon: Icons.chat_bubble_outline,
                      label: l10n.postComment,
                      count: post.commentCount,
                      onPressed: () => showCommentsSheet(context, post),
                    ),
                    railAction(
                      icon: Icons.send_outlined,
                      label: l10n.postShare,
                      onPressed: post.canBeShared
                          ? () => showShareSheet(context, post)
                          : null,
                    ),
                    if (playback != null)
                      railAction(
                        icon: playback.isMuted
                            ? Icons.volume_off_outlined
                            : Icons.volume_up_outlined,
                        label: playback.isMuted
                            ? l10n.postUnmuteVideo
                            : l10n.postMuteVideo,
                        onPressed: playback.toggleMute,
                      ),
                    railAction(
                      icon: Icons.keyboard_arrow_down,
                      label: l10n.wallNext,
                      onPressed: widget.onNext,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
