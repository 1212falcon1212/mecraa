import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

enum PhotoSource { gallery, camera }

/// A photo the user chose, ready to upload.
class PickedPhoto {
  const PickedPhoto({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

/// Client-side copy of the API's photo limits (see `photo-processor.ts` on
/// the backend).
abstract final class PhotoLimits {
  static const int maxBytes = 10 * 1024 * 1024;

  /// Photos are scaled down to this edge before upload; the API does the
  /// same, so nothing is lost and uploads stay small.
  static const double maxEdge = 2048;
}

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
        maxWidth: PhotoLimits.maxEdge,
        maxHeight: PhotoLimits.maxEdge,
        imageQuality: _jpegQuality,
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      if (bytes.length > PhotoLimits.maxBytes) {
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
