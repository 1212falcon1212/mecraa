import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// Design tokens that have no slot in Material's [ColorScheme] or [TextTheme].
///
/// Read with `Theme.of(context).extension<AzureaTokens>()!` or the
/// [AzureaThemeX.azurea] shortcut.
@immutable
class AzureaTokens extends ThemeExtension<AzureaTokens> {
  const AzureaTokens({
    required this.turquoiseAccent,
    required this.azureAccent,
    required this.primary80,
    required this.primary95,
    required this.secondary95,
    required this.surfaceVariant,
    required this.hairline,
    required this.mono,
  });

  factory AzureaTokens.fromScheme(ColorScheme scheme) {
    final isLight = scheme.brightness == Brightness.light;
    return AzureaTokens(
      turquoiseAccent: AppColors.turquoiseAccent,
      azureAccent: AppColors.azureAccent,
      primary80: AppColors.primary80,
      primary95: AppColors.primary95,
      secondary95: AppColors.secondary95,
      surfaceVariant: isLight
          ? AppColors.surfaceVariantLight
          : AppColors.surfaceVariantDark,
      hairline: scheme.outlineVariant.withValues(alpha: hairlineOpacity),
      mono: AppTypography.mono.copyWith(color: scheme.onSurfaceVariant),
    );
  }

  /// Design system: bars use `outline-variant/40` hairline borders.
  static const double hairlineOpacity = 0.4;
  static const double hairlineWidth = 1;

  /// Decorative, non-text accents (story rings, active indicators).
  final Color turquoiseAccent;
  final Color azureAccent;
  final Color primary80;
  final Color primary95;
  final Color secondary95;
  final Color surfaceVariant;

  /// Low-opacity divider used instead of shadows.
  final Color hairline;

  /// Counters and timestamps.
  final TextStyle mono;

  @override
  AzureaTokens copyWith({
    Color? turquoiseAccent,
    Color? azureAccent,
    Color? primary80,
    Color? primary95,
    Color? secondary95,
    Color? surfaceVariant,
    Color? hairline,
    TextStyle? mono,
  }) {
    return AzureaTokens(
      turquoiseAccent: turquoiseAccent ?? this.turquoiseAccent,
      azureAccent: azureAccent ?? this.azureAccent,
      primary80: primary80 ?? this.primary80,
      primary95: primary95 ?? this.primary95,
      secondary95: secondary95 ?? this.secondary95,
      surfaceVariant: surfaceVariant ?? this.surfaceVariant,
      hairline: hairline ?? this.hairline,
      mono: mono ?? this.mono,
    );
  }

  @override
  AzureaTokens lerp(AzureaTokens? other, double t) {
    if (other == null) return this;
    return AzureaTokens(
      turquoiseAccent: Color.lerp(turquoiseAccent, other.turquoiseAccent, t)!,
      azureAccent: Color.lerp(azureAccent, other.azureAccent, t)!,
      primary80: Color.lerp(primary80, other.primary80, t)!,
      primary95: Color.lerp(primary95, other.primary95, t)!,
      secondary95: Color.lerp(secondary95, other.secondary95, t)!,
      surfaceVariant: Color.lerp(surfaceVariant, other.surfaceVariant, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      mono: TextStyle.lerp(mono, other.mono, t)!,
    );
  }
}

extension AzureaThemeX on ThemeData {
  AzureaTokens get azurea => extension<AzureaTokens>()!;
}
