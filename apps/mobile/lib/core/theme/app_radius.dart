import 'package:flutter/widgets.dart';

/// Azurea Social corner radii (design/azurea_social_design_system.md).
abstract final class AppRadius {
  static const double sm = 6;

  /// `DEFAULT`
  static const double base = 12;
  static const double md = 14;
  static const double lg = 16;
  static const double xl = 24;

  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius baseAll = BorderRadius.all(Radius.circular(base));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xlAll = BorderRadius.all(Radius.circular(xl));

  /// `full`: pills and circular actions.
  static const StadiumBorder full = StadiumBorder();
}
