import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatting/time_ago.dart';
import '../../../core/media/media_image.dart';
import '../../../core/media/video_playback.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/azurea_tokens.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../core/widgets/card_avatar.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/session_controller.dart';
import '../../posts/domain/post_failure.dart';
import '../domain/story.dart';
import 'story_controllers.dart';

/// What the viewer opens with: the people to swipe through and the one to
/// start at.
class StoryViewerArgs {
  const StoryViewerArgs({required this.groups, this.initialGroup = 0});

  final List<StoryGroup> groups;
  final int initialGroup;
}

/// Kentin Nabzı: stories over the whole screen. A tap on the right or left
/// moves within one person's stories, a swipe moves between people, and
/// holding a finger down pauses.
class StoryViewerScreen extends ConsumerStatefulWidget {
  const StoryViewerScreen({super.key, required this.args});

  final StoryViewerArgs args;

  /// How long a photo stays up.
  static const Duration photoDuration = Duration(seconds: 5);

  /// Used when a video does not say how long it is.
  static const Duration fallbackVideoDuration = Duration(seconds: 15);

  @override
  ConsumerState<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends ConsumerState<StoryViewerScreen>
    with SingleTickerProviderStateMixin {
  late final List<List<Story>> _groups = [
    for (final group in widget.args.groups) [...group.stories],
  ];

  /// The story each person's page is at.
  late final List<int> _positions = [
    for (final group in widget.args.groups) group.firstUnseen,
  ];
  late int _group = widget.args.initialGroup.clamp(0, _groups.length - 1);
  late final PageController _pages = PageController(initialPage: _group);
  late final AnimationController _progress = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _next();
    });

  /// Ids of the stories reported as watched while the viewer was open.
  final Set<String> _marked = {};

  VideoPlayback? _playback;
  bool _muted = true;
  bool _held = false;

  /// True while a dialog is in front; nothing advances behind it.
  bool _busy = false;

  Story get _story => _groups[_group][_positions[_group]];

  bool get _own =>
      _story.authorId == ref.read(sessionControllerProvider).value?.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _start();
    });
  }

  @override
  void dispose() {
    _disposePlayback();
    _progress.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _disposePlayback() {
    _playback
      ?..removeListener(_onPlayback)
      ..dispose();
    _playback = null;
  }

  /// Shows the current story from its beginning.
  void _start() {
    _disposePlayback();
    final story = _story;
    _progress
      ..stop()
      ..value = 0
      ..duration = story.isVideo
          ? story.media.duration ?? StoryViewerScreen.fallbackVideoDuration
          : StoryViewerScreen.photoDuration;
    // Once per story, however often the user comes back to it.
    if (!_own && !story.seenByMe && _marked.add(story.id)) {
      ref.read(storyRailProvider.notifier).markSeen(story);
    }

    if (story.isVideo) {
      _playback =
          VideoPlayback(
              ref.read(videoControllerFactoryProvider),
              story.media.url,
            )
            ..isMuted = _muted
            ..addListener(_onPlayback)
            ..play();
    }
    setState(() {});
    _resume();
  }

  void _onPlayback() {
    if (!mounted) return;
    setState(() {});
    _resume();
  }

  /// Lets time run if nothing holds it: a finger, a dialog, or a video
  /// that is still loading.
  void _resume() {
    final playback = _playback;
    final waiting =
        playback != null && playback.controller == null && !playback.failed;
    if (_held || _busy || waiting) return;
    if (playback != null && !playback.failed && !playback.isPlaying) {
      playback.play();
    }
    if (!_progress.isAnimating && _progress.value < 1) _progress.forward();
  }

  void _pause() {
    _progress.stop();
    _playback?.pause();
  }

  void _next() {
    if (_positions[_group] < _groups[_group].length - 1) {
      _positions[_group]++;
      _start();
    } else if (_group < _groups.length - 1) {
      _pages.nextPage(duration: _pageDuration, curve: _pageCurve);
    } else {
      context.pop();
    }
  }

  void _previous() {
    if (_positions[_group] > 0) {
      _positions[_group]--;
      _start();
    } else if (_group > 0) {
      _pages.previousPage(duration: _pageDuration, curve: _pageCurve);
    } else {
      _start();
    }
  }

  static const Duration _pageDuration = AppMotion.surfaceEnter;
  static const Curve _pageCurve = AppMotion.surfaceEnterCurve;

  void _onPage(int index) {
    if (index == _group) return;
    _group = index;
    _start();
  }

  Future<void> _toggleMute() async {
    setState(() => _muted = !_muted);
    await _playback?.toggleMute();
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final story = _story;
    _busy = true;
    _pause();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.storyDeleteTitle),
        content: Text(l10n.storyDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.storyDeleteCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.storyDeleteConfirm),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await ref.read(storyRailProvider.notifier).remove(story);
      } on PostFailure {
        messenger.showSnackBar(SnackBar(content: Text(l10n.storyDeleteError)));
        if (!mounted) return;
        _busy = false;
        _resume();
        return;
      }
      if (!mounted) return;
      final stories = _groups[_group]..remove(story);
      _busy = false;
      if (stories.isEmpty) {
        context.pop();
        return;
      }
      _positions[_group] = _positions[_group].clamp(0, stories.length - 1);
      _start();
      return;
    }
    if (!mounted) return;
    _busy = false;
    _resume();
  }

  void _openAuthor() {
    final username = _story.authorUsername;
    context.pushReplacement(AppRoutes.userProfile(username));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.scrim,
      body: PageView.builder(
        controller: _pages,
        itemCount: _groups.length,
        onPageChanged: _onPage,
        itemBuilder: (context, index) {
          final current = index == _group;
          return _StoryPage(
            stories: _groups[index],
            position: _positions[index],
            progress: current ? _progress : null,
            playback: current ? _playback : null,
            muted: _muted,
            own:
                _groups[index].first.authorId ==
                ref.watch(sessionControllerProvider).value?.id,
            onPrevious: _previous,
            onNext: _next,
            onHold: (held) {
              _held = held;
              held ? _pause() : _resume();
            },
            onToggleMute: _toggleMute,
            onDelete: _delete,
            onAuthor: _openAuthor,
            onClose: () => context.pop(),
          );
        },
      ),
    );
  }
}

/// One person's page: the story it is at, with everything laid over it.
class _StoryPage extends ConsumerWidget {
  const _StoryPage({
    required this.stories,
    required this.position,
    required this.progress,
    required this.playback,
    required this.muted,
    required this.own,
    required this.onPrevious,
    required this.onNext,
    required this.onHold,
    required this.onToggleMute,
    required this.onDelete,
    required this.onAuthor,
    required this.onClose,
  });

  final List<Story> stories;
  final int position;

  /// Null for the pages next to the one being watched.
  final Animation<double>? progress;
  final VideoPlayback? playback;
  final bool muted;
  final bool own;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<bool> onHold;
  final VoidCallback onToggleMute;
  final VoidCallback onDelete;
  final VoidCallback onAuthor;
  final VoidCallback onClose;

  /// The share of the width, from the left, that goes back.
  static const double _backZone = 1 / 3;
  static const double _scrimOpacity = 0.6;
  static const double _scrimHeight = 160;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Light on the dark page in either theme.
    final foreground = theme.brightness == Brightness.dark
        ? scheme.onSurface
        : scheme.surface;
    final story = stories[position];
    final resolve = ref.watch(mediaImageResolverProvider);
    final controller = playback?.controller;
    final imageUrl = story.media.imageUrl;

    Widget scrim({required bool top}) => IgnorePointer(
      child: Container(
        height: _scrimHeight,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: top ? Alignment.topCenter : Alignment.bottomCenter,
            end: top ? Alignment.bottomCenter : Alignment.topCenter,
            colors: [
              scheme.scrim.withValues(alpha: _scrimOpacity),
              scheme.scrim.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        if (controller != null)
          VideoSurface(controller: controller)
        else if (imageUrl != null && imageUrl.isNotEmpty)
          Image(
            image: resolve(imageUrl),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        if (playback != null && controller == null)
          Center(
            child: playback!.failed
                ? Text(
                    l10n.storyVideoError,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: foreground,
                    ),
                  )
                : const CircularProgressIndicator(),
          ),
        Positioned(top: 0, left: 0, right: 0, child: scrim(top: true)),
        Positioned(bottom: 0, left: 0, right: 0, child: scrim(top: false)),
        // Taps and holds, under the controls.
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, constraints) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) =>
                  details.localPosition.dx < constraints.maxWidth * _backZone
                  ? onPrevious()
                  : onNext(),
              onLongPressStart: (_) => onHold(true),
              onLongPressEnd: (_) => onHold(false),
              onLongPressCancel: () => onHold(false),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  container: true,
                  label: l10n.storyPosition(position + 1, stories.length),
                  child: ExcludeSemantics(
                    child: Row(
                      spacing: AppSpacing.xs,
                      children: [
                        for (final index in Iterable<int>.generate(
                          stories.length,
                        ))
                          Expanded(
                            child: _Segment(
                              color: foreground,
                              value: index < position
                                  ? const AlwaysStoppedAnimation(1)
                                  : index == position && progress != null
                                  ? progress!
                                  : const AlwaysStoppedAnimation(0),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  spacing: AppSpacing.sm,
                  children: [
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onAuthor,
                        child: Row(
                          spacing: AppSpacing.sm,
                          children: [
                            CardAvatar(
                              name: story.authorUsername,
                              image: switch (story.authorAvatarUrl) {
                                final url? => resolve(url),
                                null => null,
                              },
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    spacing: AppSpacing.sm,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          story.authorUsername,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(color: foreground),
                                        ),
                                      ),
                                      Text(
                                        formatTimeAgo(l10n, story.createdAt),
                                        style: theme.azurea.mono.copyWith(
                                          color: foreground,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    story.place?.name ?? story.district.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: foreground,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (story.isVideo)
                      AppIconButton(
                        icon: muted ? Icons.volume_off : Icons.volume_up,
                        label: muted ? l10n.storySoundOn : l10n.storySoundOff,
                        color: foreground,
                        onPressed: onToggleMute,
                      ),
                    if (own)
                      AppIconButton(
                        icon: Icons.delete_outline,
                        label: l10n.storyDelete,
                        color: foreground,
                        onPressed: onDelete,
                      ),
                    AppIconButton(
                      icon: Icons.close,
                      label: l10n.storyClose,
                      color: foreground,
                      onPressed: onClose,
                    ),
                  ],
                ),
                const Spacer(),
                if (story.caption case final caption?)
                  IgnorePointer(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                      child: Text(
                        caption,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: foreground,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One bar of the segmented progress line.
class _Segment extends StatelessWidget {
  const _Segment({required this.value, required this.color});

  final Animation<double> value;
  final Color color;

  static const double _height = 3;
  static const double _trackOpacity = 0.35;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: AppRadius.smAll,
      child: AnimatedBuilder(
        animation: value,
        builder: (context, _) => LinearProgressIndicator(
          value: value.value,
          minHeight: _height,
          color: color,
          backgroundColor: color.withValues(alpha: _trackOpacity),
        ),
      ),
    );
  }
}
