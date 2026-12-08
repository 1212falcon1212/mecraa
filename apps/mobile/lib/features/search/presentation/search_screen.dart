import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/media/media_image.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/azurea_tokens.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/card_avatar.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/session_controller.dart';
import '../../network/domain/connection.dart';
import '../../network/presentation/connection_action.dart';
import '../../posts/domain/post.dart';
import '../../posts/presentation/widgets/user_post_grid.dart';
import '../../profile/presentation/widgets/profile_sections.dart';
import '../domain/search.dart';
import 'search_controller.dart';

/// Search over the people, places and posts of the user's district.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _clear() {
    _text.clear();
    ref.read(searchControllerProvider.notifier).setQuery('');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(searchControllerProvider);
    final controller = ref.read(searchControllerProvider.notifier);
    final district = ref.watch(sessionControllerProvider).value?.district;

    String kindLabel(SearchKind kind) => switch (kind) {
      SearchKind.all => l10n.searchKindAll,
      SearchKind.people => l10n.searchKindPeople,
      SearchKind.places => l10n.searchKindPlaces,
      SearchKind.posts => l10n.searchKindPosts,
    };

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _text,
          autofocus: true,
          textInputAction: TextInputAction.search,
          maxLength: SearchQueryController.maxQueryLength,
          onChanged: controller.setQuery,
          decoration: InputDecoration(
            hintText: l10n.searchHint,
            counterText: '',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
        ),
        actions: [
          ListenableBuilder(
            listenable: _text,
            builder: (context, _) => _text.text.isEmpty
                ? const SizedBox.shrink()
                : AppIconButton(
                    icon: Icons.close,
                    label: l10n.searchClear,
                    onPressed: _clear,
                  ),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: theme.azurea.hairline),
                ),
              ),
              child: Semantics(
                container: true,
                label: l10n.searchKinds,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.pageMargin,
                    vertical: AppSpacing.sm,
                  ),
                  child: Row(
                    spacing: AppSpacing.sm,
                    children: [
                      for (final kind in SearchKind.values)
                        ChoiceChip(
                          label: Text(kindLabel(kind)),
                          selected: state.kind == kind,
                          showCheckmark: false,
                          onSelected: (_) => controller.setKind(kind),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(child: _body(context, state, district?.name)),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context, SearchState state, String? district) {
    final l10n = AppLocalizations.of(context);
    final controller = ref.read(searchControllerProvider.notifier);
    final results = state.results;

    if (results == null) {
      return ListView(
        children: [
          ProfileEmptyState(
            icon: Icons.search,
            title: district == null
                ? l10n.searchHint
                : l10n.searchGuideTitle(district),
            body: l10n.searchGuideBody,
          ),
        ],
      );
    }
    final found = results.value;
    if (found == null) {
      if (results.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      final error = results.error;
      final code = error is SearchFailure
          ? error.code
          : SearchFailureCode.unknown;
      return _SearchError(
        text: switch (code) {
          SearchFailureCode.districtRequired => l10n.searchDistrictRequired,
          SearchFailureCode.unavailable => l10n.searchUnavailable,
          _ => l10n.searchError,
        },
        onRetry: code == SearchFailureCode.districtRequired
            ? null
            : controller.retry,
      );
    }
    if (found.isEmpty) {
      return ListView(
        children: [
          ProfileEmptyState(
            icon: Icons.search_off,
            title: l10n.searchEmptyTitle,
            body: l10n.searchEmptyBody,
          ),
        ],
      );
    }

    final overview = state.kind == SearchKind.all;
    final people = found.people;
    final places = found.places;
    final posts = found.posts;

    return ListView(
      // Results stay readable while the keyboard is up; dragging hides it.
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: [
        if (people != null && people.items.isNotEmpty) ...[
          _GroupHeader(
            title: l10n.searchKindPeople,
            count: people.count,
            onSeeAll: overview && people.count > people.items.length
                ? () => controller.setKind(SearchKind.people)
                : null,
          ),
          for (final person in people.items)
            _PersonRow(key: ValueKey('person-${person.id}'), person: person),
        ],
        if (places != null && places.items.isNotEmpty) ...[
          _GroupHeader(
            title: l10n.searchKindPlaces,
            count: places.count,
            onSeeAll: overview && places.count > places.items.length
                ? () => controller.setKind(SearchKind.places)
                : null,
          ),
          for (final place in places.items)
            _PlaceRow(key: ValueKey('place-${place.id}'), place: place),
        ],
        if (posts != null && posts.items.isNotEmpty) ...[
          _GroupHeader(
            title: l10n.searchKindPosts,
            count: posts.count,
            onSeeAll: overview && posts.count > posts.items.length
                ? () => controller.setKind(SearchKind.posts)
                : null,
          ),
          PostGrid(posts: posts.items),
        ],
        if (state.loadingMore)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (state.loadMoreFailed)
          _SearchError(
            text: l10n.searchLoadMoreError,
            onRetry: controller.loadMore,
          )
        else if (!overview && _hasMore(state.kind, found))
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Center(
              child: TextButton(
                onPressed: controller.loadMore,
                child: Text(l10n.searchLoadMore),
              ),
            ),
          ),
      ],
    );
  }

  static bool _hasMore(SearchKind kind, SearchResults found) => switch (kind) {
    SearchKind.people => found.people?.hasMore ?? false,
    SearchKind.places => found.places?.hasMore ?? false,
    SearchKind.posts => found.posts?.hasMore ?? false,
    SearchKind.all => false,
  };
}

class _SearchError extends StatelessWidget {
  const _SearchError({required this.text, required this.onRetry});

  final String text;

  /// Null when trying again would not help.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.xs,
        children: [
          Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: Text(l10n.locationRetry)),
        ],
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.title,
    required this.count,
    required this.onSeeAll,
  });

  final String title;
  final int count;

  /// Null when everything is already on screen.
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageMargin,
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.xs,
      ),
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: theme.textTheme.titleMedium),
          ),
          Expanded(
            child: Text(
              l10n.searchResultCount(count),
              style: theme.azurea.mono,
            ),
          ),
          if (onSeeAll != null)
            TextButton(onPressed: onSeeAll, child: Text(l10n.searchSeeAll))
          else
            const SizedBox(width: AppSpacing.sm),
        ],
      ),
    );
  }
}

class _PersonRow extends ConsumerWidget {
  const _PersonRow({super.key, required this.person});

  final NetworkUser person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final image = ref.watch(mediaImageResolverProvider);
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
            ConnectionAction(userId: person.id, username: person.username),
          ],
        ),
      ),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({super.key, required this.place});

  final PlaceDetail place;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return InkWell(
      onTap: () => context.push(AppRoutes.place(place.id)),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageMargin,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          spacing: AppSpacing.md,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: AppRadius.smAll,
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Icon(Icons.location_on_outlined, color: scheme.primary),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.name,
                    style: theme.textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    l10n.searchPlaceMeta(place.district.name, place.postCount),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}
