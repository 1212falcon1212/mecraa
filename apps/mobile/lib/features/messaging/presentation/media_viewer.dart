import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../../core/media/video_playback.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_icon_button.dart';
import '../../../l10n/app_localizations.dart';

/// What a [MediaViewer] shows: a picture, or a video at an address.
sealed class ViewedMedia {
  const ViewedMedia();
}

class ViewedPhoto extends ViewedMedia {
  const ViewedPhoto(this.image);

  final ImageProvider image;
}

class ViewedVideo extends ViewedMedia {
  const ViewedVideo(this.url);

  /// An `http(s)` address, or a `file` one for a video kept on the device.
  final Uri url;
}

/// Opens [media] over the whole screen. Completes when it is closed.
Future<void> showMediaViewer(BuildContext context, ViewedMedia media) {
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (context) => MediaViewer(media: media),
    ),
  );
}

/// A photo or a playing video on a dark page.
class MediaViewer extends ConsumerStatefulWidget {
  const MediaViewer({super.key, required this.media});

  final ViewedMedia media;

  @override
  ConsumerState<MediaViewer> createState() => _MediaViewerState();
}

class _MediaViewerState extends ConsumerState<MediaViewer> {
  VideoPlayback? _playback;

  @override
  void initState() {
    super.initState();
    final media = widget.media;
    if (media is ViewedVideo) {
      final create = ref.read(videoControllerFactoryProvider);
      _playback =
          VideoPlayback(
              // The shared factory plays network addresses only.
              media.url.isScheme('file')
                  ? (url) => VideoPlayerController.file(File.fromUri(url))
                  : create,
              media.url.toString(),
            )
            ..isMuted = false
            ..addListener(_changed)
            ..play();
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _playback
      ?..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Light on the dark page in either theme.
    final foreground = theme.brightness == Brightness.dark
        ? scheme.onSurface
        : scheme.surface;
    final playback = _playback;
    final controller = playback?.controller;

    final Widget content;
    switch (widget.media) {
      case ViewedPhoto(:final image):
        content = InteractiveViewer(
          child: Image(image: image, fit: BoxFit.contain),
        );
      case ViewedVideo():
        if (playback == null || playback.failed) {
          content = Text(
            l10n.chatMediaOpenError,
            style: theme.textTheme.bodyMedium?.copyWith(color: foreground),
          );
        } else if (controller == null) {
          content = const CircularProgressIndicator();
        } else {
          content = GestureDetector(
            onTap: playback.toggle,
            child: AspectRatio(
              aspectRatio: controller.value.aspectRatio,
              child: VideoSurface(controller: controller),
            ),
          );
        }
    }

    return Scaffold(
      backgroundColor: scheme.scrim,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(child: Center(child: content)),
            Positioned(
              top: AppSpacing.sm,
              right: AppSpacing.sm,
              child: AppIconButton(
                icon: Icons.close,
                label: l10n.chatMediaClose,
                color: foreground,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
