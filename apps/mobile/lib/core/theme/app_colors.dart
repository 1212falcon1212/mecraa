import 'package:flutter/material.dart';

/// Azurea Social color tokens (design/azurea_social_design_system.md).
///
/// Screens never reference these directly; they read `Theme.of(context)`.
abstract final class AppColors {
  static const ColorScheme light = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF00647C),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFF007F9D),
    onPrimaryContainer: Color(0xFFFAFDFF),
    secondary: Color(0xFF1D4ED8),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFF4069F2),
    onSecondaryContainer: Color(0xFFFFFBFF),
    tertiary: Color(0xFF894E00),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFA86516),
    onTertiaryContainer: Color(0xFFFFFBFF),
    error: Color(0xFFBA1A1A),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFDAD6),
    onErrorContainer: Color(0xFF93000A),
    surface: Color(0xFFF8F9FF),
    onSurface: Color(0xFF0B1C30),
    surfaceDim: Color(0xFFCBDBF5),
    surfaceBright: Color(0xFFF8F9FF),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFEFF4FF),
    surfaceContainer: Color(0xFFE5EEFF),
    surfaceContainerHigh: Color(0xFFDCE9FF),
    surfaceContainerHighest: Color(0xFFD3E4FE),
    onSurfaceVariant: Color(0xFF3E484D),
    outline: Color(0xFF6E797E),
    outlineVariant: Color(0xFFBDC8CE),
    inverseSurface: Color(0xFF213145),
    onInverseSurface: Color(0xFFEAF1FF),
    inversePrimary: Color(0xFF6CD3F7),
    // Depth comes from tonal layers and hairlines, never from shadows or tint.
    shadow: Color(0x00000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0x00000000),
  );

  static const ColorScheme dark = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF6CD3F7),
    onPrimary: Color(0xFF003543),
    primaryContainer: Color(0xFF269DBE),
    onPrimaryContainer: Color(0xFF00212B),
    secondary: Color(0xFFB7C4FF),
    onSecondary: Color(0xFF002682),
    secondaryContainer: Color(0xFF0040CB),
    onSecondaryContainer: Color(0xFFB2C0FF),
    tertiary: Color(0xFFFFB873),
    onTertiary: Color(0xFF4B2800),
    tertiaryContainer: Color(0xFFC98031),
    onTertiaryContainer: Color(0xFF301800),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorContainer: Color(0xFF93000A),
    onErrorContainer: Color(0xFFFFDAD6),
    surface: Color(0xFF031427),
    onSurface: Color(0xFFD3E4FE),
    surfaceDim: Color(0xFF031427),
    surfaceBright: Color(0xFF2A3A4F),
    surfaceContainerLowest: Color(0xFF000F21),
    surfaceContainerLow: Color(0xFF0B1C30),
    surfaceContainer: Color(0xFF102034),
    surfaceContainerHigh: Color(0xFF1B2B3F),
    surfaceContainerHighest: Color(0xFF26364A),
    onSurfaceVariant: Color(0xFFBDC8CE),
    outline: Color(0xFF879298),
    outlineVariant: Color(0xFF3E484D),
    inverseSurface: Color(0xFFD3E4FE),
    onInverseSurface: Color(0xFF213145),
    inversePrimary: Color(0xFF006780),
    shadow: Color(0x00000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0x00000000),
  );

  // Tokens with no ColorScheme slot. The design system's `surface-variant`
  // (light #D9E4EA, dark #3E484D) is deprecated in Material's ColorScheme, so
  // it is carried by [AzureaTokens] together with the accents below.
  static const Color surfaceVariantLight = Color(0xFFD9E4EA);
  static const Color surfaceVariantDark = Color(0xFF3E484D);

  /// Decorative, non-text accents only (story rings, active indicators).
  static const Color turquoiseAccent = Color(0xFF06B6D4);
  static const Color azureAccent = Color(0xFF2563EB);
  static const Color primary80 = Color(0xFF6CD3F7);
  static const Color primary95 = Color(0xFFDDF4FF);
  static const Color secondary95 = Color(0xFFEFEFFF);
}
