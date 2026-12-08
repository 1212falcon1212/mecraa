import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/azurea_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../profile/presentation/widgets/profile_sections.dart';
import '../domain/post.dart';
import '../domain/post_failure.dart';
import 'post_controllers.dart';
import 'widgets/user_post_grid.dart';

/// A place of the district with the posts shared there.
class PlaceScreen extends ConsumerWidget {
  const PlaceScreen({super.key, required this.placeId});

  final String placeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final placeState = ref.watch(placeProvider(placeId));
    final place = placeState.value;
    final error = placeState.error;
    final postsProvider = placePostsProvider(placeId);

    final Widget body;
    if (place != null) {
      body = ListView(
        children: [
          _PlaceHeader(place: place),
          PagedPostGrid(
            state: ref.watch(postsProvider),
            empty: ProfileEmptyState(
              icon: Icons.photo_library_outlined,
              title: l10n.placeEmptyTitle,
              body: l10n.placeEmptyBody,
            ),
            onRetry: () => ref.invalidate(postsProvider),
            onLoadMore: () => ref.read(postsProvider.notifier).loadMore(),
          ),
        ],
      );
    } else if (placeState.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (error is PostFailure &&
        error.code == PostFailureCode.placeUnavailable) {
      body = ListView(
        children: [
          ProfileEmptyState(
            icon: Icons.location_off_outlined,
            title: l10n.placeMissingTitle,
            body: l10n.placeMissingBody,
          ),
        ],
      );
    } else {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: [
            Text(l10n.placeLoadError),
            TextButton(
              onPressed: () => ref.invalidate(placeProvider(placeId)),
              child: Text(l10n.locationRetry),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.placeTitle)),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(postsProvider);
            try {
              ref.invalidate(placeProvider(placeId));
              await ref.read(placeProvider(placeId).future);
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

class _PlaceHeader extends StatelessWidget {
  const _PlaceHeader({required this.place});

  final PlaceDetail place;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.azurea.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.pageMargin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.xs,
          children: [
            Text(place.name, style: theme.textTheme.headlineSmall),
            Row(
              spacing: AppSpacing.xs,
              children: [
                Icon(
                  Icons.location_on,
                  size: theme.textTheme.bodyMedium?.fontSize,
                  color: scheme.primary,
                ),
                Expanded(
                  child: Text(
                    l10n.placeLocation(
                      place.district.name,
                      place.district.provinceName,
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              l10n.placePostCount(place.postCount),
              style: theme.azurea.mono,
            ),
          ],
        ),
      ),
    );
  }
}
