import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/media/media_image.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/post_media.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/post.dart';
import '../post_controllers.dart';

/// A user's posts as a three-column grid. Meant to sit inside a scrolling
/// profile, so it sizes itself to its content.
class UserPostGrid extends ConsumerWidget {
  const UserPostGrid({super.key, required this.username, required this.empty});

  final String username;

  /// Shown when the user has no posts the viewer may see.
  final Widget empty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = userPostsProvider(username);
    return PagedPostGrid(
      state: ref.watch(provider),
      empty: empty,
      onRetry: () => ref.invalidate(provider),
      onLoadMore: () => ref.read(provider.notifier).loadMore(),
    );
  }
}

/// Posts that arrive in pages, as a three-column grid with its loading,
/// error and "more" states. Sizes itself to its content.
class PagedPostGrid extends StatelessWidget {
  const PagedPostGrid({
    super.key,
    required this.state,
    required this.empty,
    required this.onRetry,
    required this.onLoadMore,
  });

  final AsyncValue<UserPostsState> state;

  /// Shown when there is no post the viewer may see.
  final Widget empty;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final posts = state.value;

    if (posts == null) {
      if (state.hasError && !state.isLoading) {
        return _GridMessage(text: l10n.postGridLoadError, onRetry: onRetry);
      }
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.section),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (posts.items.isEmpty) return empty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PostGrid(posts: posts.items),
        if (posts.loadingMore)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (posts.loadMoreFailed)
          _GridMessage(text: l10n.postGridLoadError, onRetry: onLoadMore)
        else if (posts.hasMore)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: TextButton(
              onPressed: onLoadMore,
              child: Text(l10n.postGridLoadMore),
            ),
          ),
      ],
    );
  }
}

/// Posts as three columns of tiles that open the post. Sizes itself to
/// its content.
class PostGrid extends StatelessWidget {
  const PostGrid({super.key, required this.posts});

  final List<Post> posts;

  static const int _columns = 3;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: _columns,
      childAspectRatio: PostMediaView.photoAspectRatio,
      mainAxisSpacing: AppSpacing.xs,
      crossAxisSpacing: AppSpacing.xs,
      padding: const EdgeInsets.all(AppSpacing.xs),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [for (final post in posts) _PostTile(post: post)],
    );
  }
}

class _PostTile extends ConsumerWidget {
  const _PostTile({required this.post});

  final Post post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final photo = post.media.firstOrNull;
    final text = post.text ?? '';

    return Semantics(
      button: true,
      label: photo != null ? l10n.postGridPhoto : l10n.postGridText(text),
      child: ClipRRect(
        borderRadius: AppRadius.smAll,
        child: Material(
          color: scheme.surfaceContainerLow,
          child: InkWell(
            onTap: () => context.push(AppRoutes.post(post.id)),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (photo != null)
                  Image(
                    image: ref.watch(mediaImageResolverProvider)(
                      photo.imageUrl ?? photo.url,
                    ),
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                    errorBuilder: (context, error, stackTrace) => Icon(
                      Icons.broken_image_outlined,
                      color: scheme.outlineVariant,
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: ExcludeSemantics(
                      child: Text(
                        text,
                        style: theme.textTheme.bodySmall,
                        overflow: TextOverflow.fade,
                      ),
                    ),
                  ),
                if (photo != null && photo.isVideo)
                  Positioned(
                    bottom: AppSpacing.xs,
                    right: AppSpacing.xs,
                    child: Icon(
                      Icons.play_circle,
                      size: theme.textTheme.titleMedium?.fontSize,
                      color: scheme.surfaceContainerLowest,
                    ),
                  ),
                if (post.visibility == PostVisibility.network)
                  Positioned(
                    top: AppSpacing.xs,
                    right: AppSpacing.xs,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: scheme.inverseSurface,
                        shape: AppRadius.full,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        child: Icon(
                          Icons.group,
                          size: theme.textTheme.labelLarge?.fontSize,
                          color: scheme.onInverseSurface,
                          semanticLabel: l10n.postVisibilityNetworkBadge,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GridMessage extends StatelessWidget {
  const _GridMessage({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        spacing: AppSpacing.xs,
        children: [
          Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          TextButton(onPressed: onRetry, child: Text(l10n.locationRetry)),
        ],
      ),
    );
  }
}
