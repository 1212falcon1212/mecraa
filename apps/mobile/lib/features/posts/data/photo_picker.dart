import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../domain/post.dart';

enum PhotoSource { gallery, camera }

enum PhotoPickFailureCode {
  /// The user has not allowed access to photos or the camera.
  denied,
  tooLarge,
  unknown,
}

class PhotoPickFailure implements Exception {
  const PhotoPickFailure(this.code);

  final PhotoPickFailureCode code;

  @override
  String toString() => 'PhotoPickFailure(${code.name})';
}

/// Lets the user choose or take a photo.
class PhotoPicker {
  const PhotoPicker();

  static const int _jpegQuality = 90;

  /// Null when the user backed out. Throws [PhotoPickFailure].
  Future<PickedPhoto?> pick(PhotoSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: switch (source) {
          PhotoSource.gallery => ImageSource.gallery,
          PhotoSource.camera => ImageSource.camera,
        },
        // Re-encoding on the device keeps uploads small; it also turns HEIC
        // into JPEG, which the API accepts.
        maxWidth: PostLimits.photoMaxEdge,
        maxHeight: PostLimits.photoMaxEdge,
        imageQuality: _jpegQuality,
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      if (bytes.length > PostLimits.photoMaxBytes) {
        throw const PhotoPickFailure(PhotoPickFailureCode.tooLarge);
      }
      return PickedPhoto(bytes: bytes, name: file.name);
    } on PlatformException catch (error) {
      throw PhotoPickFailure(
        error.code.contains('access_denied')
            ? PhotoPickFailureCode.denied
            : PhotoPickFailureCode.unknown,
      );
    }
  }
}

final photoPickerProvider = Provider<PhotoPicker>((ref) => const PhotoPicker());
