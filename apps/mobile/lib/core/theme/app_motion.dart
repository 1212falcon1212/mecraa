import 'package:flutter/animation.dart';

/// Azurea Social motion tokens (design/azurea_social_design_system.md).
abstract final class AppMotion {
  /// `state-change`: likes, bookmarks, taps. Transform and opacity only.
  static const Duration stateChange = Duration(milliseconds: 120);
  static const Curve stateChangeCurve = Curves.easeOut;

  /// `surface-enter`: sheets, drawers and view transitions coming in.
  static const Duration surfaceEnter = Duration(milliseconds: 220);
  static const Curve surfaceEnterCurve = Cubic(0.2, 0, 0, 1);

  /// `surface-exit`: sheets, drawers and view transitions going out.
  static const Duration surfaceExit = Duration(milliseconds: 150);
  static const Curve surfaceExitCurve = Cubic(0.3, 0, 1, 1);
}
