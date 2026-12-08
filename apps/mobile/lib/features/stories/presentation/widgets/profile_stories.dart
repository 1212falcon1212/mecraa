import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/formatting/time_ago.dart';
import '../../../../core/media/media_image.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/azurea_tokens.dart';
import '../../../../core/widgets/card_avatar.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/story.dart';
import '../story_controllers.dart';
import '../story_viewer_screen.dart';
import 'story_rail.dart';

/// The stories on a profile. On the user's own profile it has two views:
/// the running stories, with a way to add one, and the archive only they
/// see. On someone else's it shows the running stories the user may see,
/// and nothing at all when there are none.
class ProfileStories extends ConsumerStatefulWidget {
  const ProfileStories({super.key, required this.username, required this.own});

  final String username;

  /// The profile is the signed-in user's.
  final bool own;

  @override
  ConsumerState<ProfileStories> createState() => _ProfileStoriesState();
}

class _ProfileStoriesState extends ConsumerState<ProfileStories> {
  bool _archive = false;

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final story = await context.push<Story>(AppRoutes.storyCreate);
    if (story == null || !mounted) return;
    ref.read(storyRailProvider.notifier).add(story);
    messenger.showSnackBar(SnackBar(content: Text(l10n.storyCreateSuccess)));
  }

  Future<void> _open(List<Story> stories, int index) async {
    await context.push(
      AppRoutes.stories,
      extra: StoryViewerArgs(
        groups: [StoryGroup(stories: stories)],
        initialStory: index,
      ),
    );
    if (!mounted) return;
    // The rings follow what was just watched, the archive what was changed.
    if (widget.own) {
      ref.invalidate(storyArchiveProvider);
    } else {
      ref.invalidate(userStoriesProvider(widget.username));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final resolve = ref.watch(mediaImageResolverProvider);

    Widget tile(List<Story> stories, int index, {required bool archived}) {
      final story = stories[index];
      final image = story.media.imageUrl;
      return StoryTile(
        key: ValueKey('profile-story-${story.id}'),
        label: formatTimeAgo(l10n, story.createdAt),
        muted: story.seenByMe,
        child: CardAvatar(
          name: story.authorUsername,
          image: image == null || image.isEmpty ? null : resolve(image),
          size: CardAvatarSize.story,
          ring: story.seenByMe ? CardAvatarRing.seen : CardAvatarRing.unseen,
          semanticLabel: archived
              ? l10n.profileStoryArchived(index + 1)
              : l10n.profileStoryItem(index + 1),
          onTap: () => _open(stories, index),
        ),
      );
    }

    Widget rail(List<Widget> tiles) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.md,
        children: tiles,
      ),
    );

    Widget note(String text, {VoidCallback? onRetry}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: Text(l10n.locationRetry)),
        ],
      ),
    );

    Widget section(List<Widget> children) => DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.azurea.hairline)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: children,
        ),
      ),
    );

    if (!widget.own) {
      final stories =
          ref.watch(userStoriesProvider(widget.username)).value ?? const [];
      if (stories.isEmpty) return const SizedBox.shrink();
      return section([
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageMargin,
          ),
          child: Text(
            l10n.profileStoriesRecent,
            style: theme.textTheme.labelLarge,
          ),
        ),
        rail([
          for (final index in Iterable<int>.generate(stories.length))
            tile(stories, index, archived: false),
        ]),
      ]);
    }

    final mine = ref.watch(storyRailProvider).value?.mine ?? const <Story>[];
    final archive = ref.watch(storyArchiveProvider);
    final kept = archive.value;

    final Widget body;
    if (!_archive) {
      body = rail([
        StoryTile(
          key: const ValueKey('profile-story-add'),
          label: l10n.profileStoriesNew,
          child: _AddTile(label: l10n.profileStoriesNewLabel, onTap: _create),
        ),
        for (final index in Iterable<int>.generate(mine.length))
          tile(mine, index, archived: false),
      ]);
    } else if (kept == null) {
      body = archive.hasError
          ? note(
              l10n.profileStoriesArchiveError,
              onRetry: () => ref.invalidate(storyArchiveProvider),
            )
          : const Center(child: CircularProgressIndicator());
    } else if (kept.items.isEmpty) {
      body = note(l10n.profileStoriesArchiveEmpty);
    } else {
      body = rail([
        for (final index in Iterable<int>.generate(kept.items.length))
          tile(kept.items, index, archived: true),
      ]);
    }

    return section([
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
        child: Row(
          spacing: AppSpacing.sm,
          children: [
            Expanded(
              child: Semantics(
                container: true,
                label: l10n.profileStoriesTabs,
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    ChoiceChip(
                      label: Text(l10n.profileStoriesRecent),
                      selected: !_archive,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _archive = false),
                    ),
                    ChoiceChip(
                      label: Text(l10n.profileStoriesArchive),
                      selected: _archive,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _archive = true),
                    ),
                  ],
                ),
              ),
            ),
            if (_archive && kept != null)
              Text(
                l10n.profileStoriesCount(kept.items.length, kept.limit),
                style: theme.azurea.mono.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
      body,
      if (!_archive && mine.isEmpty) note(l10n.profileStoriesRecentEmpty),
      if (_archive && kept != null && kept.items.isNotEmpty)
        note(l10n.profileStoriesArchiveHint),
    ]);
  }
}

/// The dashed card that starts a new story.
class _AddTile extends StatelessWidget {
  const _AddTile({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = CardAvatarSize.story;
    final radius = BorderRadius.circular(size.radius);
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: scheme.primary),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: Icon(Icons.add, color: scheme.primary),
          ),
        ),
      ),
    );
  }
}
