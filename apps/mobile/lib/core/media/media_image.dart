import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Turns a media URL from the API into an image. A provider so that widget
/// tests can show pictures without a network.
typedef MediaImageResolver = ImageProvider Function(String url);

final mediaImageResolverProvider = Provider<MediaImageResolver>(
  (ref) => NetworkImage.new,
);
