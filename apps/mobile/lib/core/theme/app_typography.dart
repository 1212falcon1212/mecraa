import 'package:flutter/material.dart';

/// Azurea Social type scale (design/azurea_social_design_system.md).
///
/// The app is mobile-only, so `displayLarge` and `headlineLarge` use the
/// design system's `-mobile` variants. Sizes are in logical pixels and line
/// heights are expressed as multiples of the font size.
abstract final class AppTypography {
  static const String displayFamily = 'Wix Madefor Display';
  static const String bodyFamily = 'Instrument Sans';
  static const String monoFamily = 'Source Code Pro';

  static TextStyle _style(
    String family,
    double size,
    FontWeight weight,
    double lineHeight,
    double letterSpacing,
  ) {
    return TextStyle(
      fontFamily: family,
      fontSize: size,
      fontWeight: weight,
      // The bundled fonts are variable; pin the weight axis explicitly.
      fontVariations: [FontVariation.weight(weight.value.toDouble())],
      height: lineHeight / size,
      letterSpacing: letterSpacing,
    );
  }

  /// `display-lg` (36/42) for tablet-width layouts; unused on phones.
  static final TextStyle displayLargeWide = _style(
    displayFamily,
    36,
    FontWeight.w700,
    42,
    -0.5,
  );

  /// `headline-lg` (34/40) for tablet-width layouts; unused on phones.
  static final TextStyle headlineLargeWide = _style(
    displayFamily,
    34,
    FontWeight.w700,
    40,
    -0.3,
  );

  /// `mono-sm`: counters and timestamps, with tabular figures.
  static final TextStyle mono = _style(
    monoFamily,
    12,
    FontWeight.w500,
    16,
    0,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  static final TextTheme textTheme = TextTheme(
    // display-lg-mobile
    displayLarge: _style(displayFamily, 28, FontWeight.w700, 34, -0.4),
    // headline-lg-mobile
    headlineLarge: _style(displayFamily, 24, FontWeight.w700, 30, -0.25),
    // headline-md
    headlineMedium: _style(displayFamily, 20, FontWeight.w600, 26, -0.2),
    titleLarge: _style(bodyFamily, 18, FontWeight.w600, 24, -0.1),
    titleMedium: _style(bodyFamily, 15, FontWeight.w600, 20, 0),
    titleSmall: _style(bodyFamily, 14, FontWeight.w600, 18, 0),
    bodyLarge: _style(bodyFamily, 16, FontWeight.w400, 24, 0),
    bodyMedium: _style(bodyFamily, 14, FontWeight.w400, 20, 0),
    bodySmall: _style(bodyFamily, 12, FontWeight.w400, 16, 0.1),
    labelLarge: _style(bodyFamily, 14, FontWeight.w600, 18, 0.1),
    labelMedium: _style(bodyFamily, 12, FontWeight.w500, 16, 0.2),
    labelSmall: _style(bodyFamily, 11, FontWeight.w500, 14, 0.2),
  );
}
