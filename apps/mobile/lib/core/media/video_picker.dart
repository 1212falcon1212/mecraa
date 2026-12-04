import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'photo_picker.dart';

/// A video the user chose. It stays on disk; videos are too large to hold
/// in memory.
class PickedVideo {
  const PickedVideo({
    required this.path,
    required this.name,
    required this.sizeBytes,
  });

  final String path;
  final String name;
  final int sizeBytes;
}

/// Client-side copy of the API's video limits (see `video-processor.ts` on
/// the backend).
abstract final class VideoLimits {
  static const int maxBytes = 100 * 1024 * 1024;
  static const Duration maxLength = Duration(seconds: 60);
}

/// Lets the user choose or record a video.
class VideoPicker {
  const VideoPicker();

  /// Null when the user backed out. Throws [PhotoPickFailure], whose codes
  /// apply to videos as they do to photos.
  Future<PickedVideo?> pick(PhotoSource source) async {
    try {
      final file = await ImagePicker().pickVideo(
        source: switch (source) {
          PhotoSource.gallery => ImageSource.gallery,
          PhotoSource.camera => ImageSource.camera,
        },
        maxDuration: VideoLimits.maxLength,
      );
      if (file == null) return null;
      final sizeBytes = await File(file.path).length();
      if (sizeBytes > VideoLimits.maxBytes) {
        throw const PhotoPickFailure(PhotoPickFailureCode.tooLarge);
      }
      return PickedVideo(
        path: file.path,
        name: file.name,
        sizeBytes: sizeBytes,
      );
    } on PlatformException catch (error) {
      throw PhotoPickFailure(
        error.code.contains('access_denied')
            ? PhotoPickFailureCode.denied
            : PhotoPickFailureCode.unknown,
      );
    }
  }
}

final videoPickerProvider = Provider<VideoPicker>((ref) => const VideoPicker());
