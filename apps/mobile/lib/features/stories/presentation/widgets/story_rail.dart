import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/media/media_image.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/azurea_tokens.dart';
import '../../../../core/widgets/card_avatar.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../auth/presentation/session_controller.dart';
import '../../domain/story.dart';
import '../story_controllers.dart';
import '../story_viewer_screen.dart';

/// Kentin Nabzı on the home screen: a way to add a story, the user's own
/// stories, then those of connections and of the district.
class StoryRailSection extends ConsumerWidget {
  const StoryRailSection({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final story = await context.push<Story>(AppRoutes.storyCreate);
    if (story == null) return;
    ref.read(storyRailProvider.notifier).add(story);
    messenger.showSnackBar(SnackBar(content: Text(l10n.storyCreateSuccess)));
  }

  void _open(BuildContext context, List<StoryGroup> groups, int index) {
    context.push(
      AppRoutes.stories,
      extra: StoryViewerArgs(groups: groups, initialGroup: index),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final user = ref.watch(sessionControllerProvider).value;
    // Until the stories arrive, and if they cannot be loaded, the rail
    // still offers to add one.
    final rail = ref.watch(storyRailProvider).value ?? const StoryRail();
    final resolve = ref.watch(mediaImageResolverProvider);
    ImageProvider? image(String? url) => url == null ? null : resolve(url);

    final tiles = <Widget>[
      StoryTile(
        key: const ValueKey('story-add'),
        label: l10n.storyAdd,
        child: CardAvatar(
          name: user?.username ?? '',
          image: image(user?.avatarUrl),
          size: CardAvatarSize.story,
          ring: CardAvatarRing.seen,
          showAddBadge: true,
          semanticLabel: l10n.avatarAddStory,
          onTap: () => _create(context, ref),
        ),
      ),
      if (rail.mine.isNotEmpty)
        StoryTile(
          key: const ValueKey('story-mine'),
          label: l10n.storyMine,
          child: CardAvatar(
            name: user?.username ?? '',
            image: image(rail.mine.last.media.imageUrl),
            size: CardAvatarSize.story,
            ring: CardAvatarRing.seen,
            semanticLabel: l10n.storyMine,
            onTap: () => _open(context, [StoryGroup(stories: rail.mine)], 0),
          ),
        ),
      for (final (index, group) in rail.groups.indexed)
        StoryTile(
          key: ValueKey('story-${group.authorId}'),
          label: group.authorUsername,
          muted: !group.hasUnseen,
          child: CardAvatar(
            name: group.authorUsername,
            image: image(group.authorAvatarUrl),
            size: CardAvatarSize.story,
            ring: group.hasUnseen ? CardAvatarRing.unseen : CardAvatarRing.seen,
            semanticLabel: l10n.storyOf(group.authorUsername),
            onTap: () => _open(context, rail.groups, index),
          ),
        ),
    ];

    return Semantics(
      container: true,
      label: l10n.storyRailLabel,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: theme.azurea.hairline)),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageMargin,
            vertical: AppSpacing.md,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.md,
            children: tiles,
          ),
        ),
      ),
    );
  }
}

/// A story card with a short label under it.
class StoryTile extends StatelessWidget {
  const StoryTile({
    super.key,
    required this.label,
    required this.child,
    this.muted = false,
  });

  final String label;
  final Widget child;

  /// Already watched: the name steps back.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: CardAvatarSize.story.width + AppSpacing.sm,
      child: Column(
        spacing: AppSpacing.xs,
        children: [
          child,
          ExcludeSemantics(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: muted ? scheme.onSurfaceVariant : scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
