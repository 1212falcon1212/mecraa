import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/time_ago.dart';
import '../../../core/media/media_image.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/post_card.dart';
import '../../../core/widgets/post_media.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/post_failure.dart';
import 'post_controllers.dart';
import 'post_messages.dart';

/// A single post. Likes, comments and sharing join with their own features;
/// until then their buttons are shown disabled.
class PostScreen extends ConsumerWidget {
  const PostScreen({super.key, required this.postId});

  final String postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = postProvider(postId);
    final state = ref.watch(provider);
    final post = state.value;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.postScreenTitle)),
      body: SafeArea(
        child: switch (state) {
          _ when post != null => ListView(
            children: [
              PostCard(
                authorName: post.authorUsername,
                authorAvatar: switch (post.authorAvatarUrl) {
                  final url? => ref.watch(mediaImageResolverProvider)(url),
                  null => null,
                },
                onAuthorTap: () =>
                    context.push(AppRoutes.userProfile(post.authorUsername)),
                placeName: post.place?.name,
                media: switch (post.media.firstOrNull) {
                  final photo? => PostPhoto(
                    image: ref.watch(mediaImageResolverProvider)(photo.url),
                    description: l10n.postPhotoDescription(post.authorUsername),
                  ),
                  null => null,
                },
                caption: post.text,
                likeCount: 0,
                commentCount: 0,
                timeLabel: formatTimeAgo(l10n, post.createdAt),
              ),
            ],
          ),
          AsyncError(:final error) when !state.isLoading => _Problem(
            failure: error is PostFailure
                ? error
                : const PostFailure(PostFailureCode.unknown),
            onRetry: () => ref.invalidate(provider),
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _Problem extends StatelessWidget {
  const _Problem({required this.failure, required this.onRetry});

  final PostFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final notFound = failure.code == PostFailureCode.notFound;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.section),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: [
            Icon(
              notFound
                  ? Icons.visibility_off_outlined
                  : Icons.cloud_off_outlined,
              size: AppSpacing.section,
              color: scheme.onSurfaceVariant,
            ),
            Text(
              notFound ? l10n.postNotFoundTitle : l10n.postLoadError,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            Text(
              notFound
                  ? l10n.postNotFoundBody
                  : postFailureMessage(l10n, failure),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            // Asking again does not make a hidden post appear.
            if (!notFound)
              TextButton(onPressed: onRetry, child: Text(l10n.locationRetry)),
          ],
        ),
      ),
    );
  }
}
