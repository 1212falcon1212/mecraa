import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../formatting/count_format.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/azurea_tokens.dart';
import 'pressable_scale.dart';

/// Media attached to a post. Text-only posts have none.
sealed class PostMedia {
  const PostMedia();
}

/// A portrait photo, shown at 3:4.
class PostPhoto extends PostMedia {
  const PostPhoto({this.image, this.description});

  final ImageProvider? image;

  /// Accessibility description of the picture.
  final String? description;
}

/// A vertical video, shown at 9:16. This widget only renders the frame and
/// controls; the caller owns playback and passes the moving picture in as
/// [surface].
class PostVideo extends PostMedia {
  const PostVideo({
    this.cover,
    required this.duration,
    this.progress = 0,
    this.isPlaying = false,
    this.isMuted = true,
    this.isLoading = false,
    this.surface,
    this.description,
  });

  final ImageProvider? cover;

  /// The playing video, drawn over [cover] once it has frames.
  final Widget? surface;

  /// True while the video is being fetched after play was asked for.
  final bool isLoading;
  final Duration duration;

  /// Played fraction, 0..1.
  final double progress;
  final bool isPlaying;
  final bool isMuted;
  final String? description;
}

class PostMediaView extends StatelessWidget {
  const PostMediaView({
    super.key,
    required this.media,
    this.onPlayPause,
    this.onToggleMute,
  });

  final PostMedia media;
  final VoidCallback? onPlayPause;
  final VoidCallback? onToggleMute;

  static const double photoAspectRatio = 3 / 4;
  static const double videoAspectRatio = 9 / 16;
  static const double _playButtonSize = 56;
  static const double _muteButtonSize = 32;
  static const double _progressHeight = 4;
  static const double _overlayOpacity = 0.8;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = theme.azurea;
    final l10n = AppLocalizations.of(context);

    final (image, ratio, description) = switch (media) {
      PostPhoto(:final image, :final description) => (
        image,
        photoAspectRatio,
        description,
      ),
      PostVideo(:final cover, :final description) => (
        cover,
        videoAspectRatio,
        description,
      ),
    };

    return ClipRRect(
      borderRadius: AppRadius.xlAll,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: AppRadius.xlAll,
          border: Border.all(color: tokens.hairline),
        ),
        child: AspectRatio(
          aspectRatio: ratio,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (image == null)
                ColoredBox(
                  color: scheme.surfaceContainerLow,
                  child: Icon(
                    media is PostVideo
                        ? Icons.videocam_outlined
                        : Icons.image_outlined,
                    color: scheme.outlineVariant,
                    size: theme.textTheme.displayLarge?.fontSize,
                    semanticLabel: description,
                  ),
                )
              else
                Image(
                  image: image,
                  fit: BoxFit.cover,
                  semanticLabel: description,
                ),
              if (media case PostVideo(:final surface?))
                GestureDetector(onTap: onPlayPause, child: surface),
              if (media case final PostVideo video) ...[
                Positioned(
                  top: AppSpacing.md,
                  right: AppSpacing.md,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: ShapeDecoration(
                      color: scheme.inverseSurface.withValues(
                        alpha: _overlayOpacity,
                      ),
                      shape: AppRadius.full,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: AppSpacing.xs,
                      children: [
                        Icon(
                          Icons.play_circle,
                          size: tokens.mono.fontSize,
                          color: scheme.onInverseSurface,
                        ),
                        Text(
                          formatMediaDuration(video.duration),
                          style: tokens.mono.copyWith(
                            color: scheme.onInverseSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (video.isLoading)
                  const Center(child: CircularProgressIndicator())
                else if (!video.isPlaying)
                  Center(
                    child: PressableScale(
                      child: Semantics(
                        button: true,
                        label: l10n.postPlayVideo,
                        child: GestureDetector(
                          onTap: onPlayPause,
                          child: Container(
                            width: _playButtonSize,
                            height: _playButtonSize,
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerLowest.withValues(
                                alpha: 0.9,
                              ),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: tokens.turquoiseAccent.withValues(
                                  alpha: 0.7,
                                ),
                                width: 2,
                              ),
                            ),
                            child: Icon(
                              Icons.play_arrow,
                              color: scheme.primary,
                              size: theme.textTheme.displayLarge?.fontSize,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: AppSpacing.md,
                  bottom: AppSpacing.md,
                  child: PressableScale(
                    pressedScale: PressableScale.iconPressedScale,
                    child: Semantics(
                      button: true,
                      label: video.isMuted
                          ? l10n.postUnmuteVideo
                          : l10n.postMuteVideo,
                      child: GestureDetector(
                        onTap: onToggleMute,
                        child: Container(
                          width: _muteButtonSize,
                          height: _muteButtonSize,
                          decoration: BoxDecoration(
                            color: scheme.inverseSurface.withValues(
                              alpha: _overlayOpacity,
                            ),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            video.isMuted
                                ? Icons.volume_off_outlined
                                : Icons.volume_up_outlined,
                            color: scheme.onInverseSurface,
                            size: theme.textTheme.bodyLarge?.fontSize,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: LinearProgressIndicator(
                    value: video.progress.clamp(0, 1).toDouble(),
                    minHeight: _progressHeight,
                    color: tokens.turquoiseAccent,
                    backgroundColor: scheme.surfaceContainerLowest.withValues(
                      alpha: 0.3,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
