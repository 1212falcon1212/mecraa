import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

/// Creates the player for a video address. A provider so that widget tests
/// can do without the platform's player.
typedef VideoControllerFactory = VideoPlayerController Function(Uri url);

final videoControllerFactoryProvider = Provider<VideoControllerFactory>(
  (ref) => VideoPlayerController.networkUrl,
);

/// Playback of one post's video. Nothing is loaded until [play] is called.
class VideoPlayback extends ChangeNotifier {
  VideoPlayback(this._create, this.url);

  final VideoControllerFactory _create;
  final String url;

  VideoPlayerController? _controller;
  bool _disposed = false;

  /// Videos start silent, as they do in every feed.
  bool isMuted = true;
  bool failed = false;

  /// The player once it can show frames.
  VideoPlayerController? get controller =>
      _controller?.value.isInitialized ?? false ? _controller : null;

  bool get isPlaying => _controller?.value.isPlaying ?? false;

  /// True between asking to play and the first frame.
  bool get isLoading => _controller != null && controller == null && !failed;

  /// Played fraction, 0..1.
  double get progress {
    final value = controller?.value;
    if (value == null || value.duration == Duration.zero) return 0;
    return value.position.inMilliseconds / value.duration.inMilliseconds;
  }

  Future<void> play() async {
    failed = false;
    var controller = _controller;
    if (controller == null) {
      controller = _controller = _create(Uri.parse(url));
      controller.addListener(notifyListeners);
      notifyListeners();
      try {
        await controller.initialize();
        if (_disposed) return;
        await controller.setLooping(true);
        await controller.setVolume(isMuted ? 0 : 1);
      } on Object {
        if (_disposed) return;
        controller.removeListener(notifyListeners);
        await controller.dispose();
        _controller = null;
        failed = true;
        notifyListeners();
        return;
      }
    }
    if (_disposed) return;
    await controller.play();
  }

  Future<void> pause() async => _controller?.pause();

  Future<void> toggle() => isPlaying ? pause() : play();

  Future<void> toggleMute() async {
    isMuted = !isMuted;
    notifyListeners();
    await _controller?.setVolume(isMuted ? 0 : 1);
  }

  @override
  void dispose() {
    _disposed = true;
    _controller?.removeListener(notifyListeners);
    _controller?.dispose();
    super.dispose();
  }
}

/// The frames of [controller], scaled to cover the space it is given.
class VideoSurface extends StatelessWidget {
  const VideoSurface({super.key, required this.controller});

  final VideoPlayerController controller;

  @override
  Widget build(BuildContext context) {
    final size = controller.value.size;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }
}
