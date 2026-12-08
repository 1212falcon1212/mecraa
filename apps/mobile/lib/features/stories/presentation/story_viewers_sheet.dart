import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatting/time_ago.dart';
import '../../../core/media/media_image.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/azurea_tokens.dart';
import '../../../core/widgets/card_avatar.dart';
import '../../../core/widgets/sheet_header.dart';
import '../../../l10n/app_localizations.dart';
import '../../posts/domain/post_failure.dart';
import '../data/story_repository.dart';
import '../domain/story.dart';

/// Shows who watched one of the user's own stories. Completes when closed.
Future<void> showStoryViewersSheet(BuildContext context, Story story) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _StoryViewersSheet(story: story),
  );
}

class _StoryViewersSheet extends ConsumerStatefulWidget {
  const _StoryViewersSheet({required this.story});

  final Story story;

  @override
  ConsumerState<_StoryViewersSheet> createState() => _StoryViewersSheetState();
}

class _StoryViewersSheetState extends ConsumerState<_StoryViewersSheet> {
  final List<StoryViewer> _items = [];
  String? _cursor;
  bool _loading = true;
  bool _failed = false;

  /// The share of the screen the sheet takes.
  static const double _heightFactor = 0.6;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await ref
          .read(storyRepositoryProvider)
          .viewers(widget.story.id, cursor: _cursor);
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items);
        _cursor = page.nextCursor;
        _loading = false;
      });
    } on PostFailure {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final resolve = ref.watch(mediaImageResolverProvider);

    final Widget body;
    if (_items.isEmpty && _loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_items.isEmpty && _failed) {
      body = SheetMessage(
        icon: Icons.cloud_off_outlined,
        title: l10n.storyViewersError,
        action: TextButton(onPressed: _load, child: Text(l10n.locationRetry)),
      );
    } else if (_items.isEmpty) {
      body = SheetMessage(
        icon: Icons.visibility_outlined,
        title: l10n.storyViewersEmpty,
      );
    } else {
      body = ListView.builder(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        itemCount: _items.length + 1,
        itemBuilder: (context, index) {
          if (index == _items.length) {
            if (_loading) {
              return const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (_cursor == null && !_failed) return const SizedBox.shrink();
            return Center(
              child: TextButton(
                onPressed: _load,
                child: Text(
                  _failed ? l10n.locationRetry : l10n.storyViewersMore,
                ),
              ),
            );
          }
          final viewer = _items[index];
          return ListTile(
            leading: CardAvatar(
              name: viewer.user.username,
              image: switch (viewer.user.avatarUrl) {
                final url? => resolve(url),
                null => null,
              },
            ),
            title: Text(viewer.user.username),
            subtitle: switch (viewer.user.displayName) {
              final name? => Text(name),
              null => null,
            },
            trailing: Text(
              formatTimeAgo(l10n, viewer.viewedAt),
              style: theme.azurea.mono,
            ),
          );
        },
      );
    }

    return FractionallySizedBox(
      heightFactor: _heightFactor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            title: l10n.storyViewers,
            subtitle: l10n.storyViewCount(
              widget.story.viewCount ?? _items.length,
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}
