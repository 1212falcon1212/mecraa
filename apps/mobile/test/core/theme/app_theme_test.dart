import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mecraa/core/theme/app_motion.dart';
import 'package:mecraa/core/theme/app_radius.dart';
import 'package:mecraa/core/theme/app_spacing.dart';
import 'package:mecraa/core/theme/app_theme.dart';
import 'package:mecraa/core/theme/app_typography.dart';
import 'package:mecraa/core/theme/azurea_tokens.dart';
import 'package:mecraa/features/theme_preview/presentation/theme_preview_screen.dart';
import 'package:mecraa/l10n/app_localizations.dart';

// Expected values are copied from design/azurea_social_design_system.md.

void main() {
  group('colors', () {
    test('light scheme matches the design tokens', () {
      final scheme = AppTheme.light.colorScheme;

      expect(scheme.brightness, Brightness.light);
      expect(scheme.primary, const Color(0xFF00647C));
      expect(scheme.onPrimary, const Color(0xFFFFFFFF));
      expect(scheme.primaryContainer, const Color(0xFF007F9D));
      expect(scheme.secondary, const Color(0xFF1D4ED8));
      expect(scheme.secondaryContainer, const Color(0xFF4069F2));
      expect(scheme.tertiary, const Color(0xFF894E00));
      expect(scheme.error, const Color(0xFFBA1A1A));
      expect(scheme.surface, const Color(0xFFF8F9FF));
      expect(scheme.onSurface, const Color(0xFF0B1C30));
      expect(scheme.surfaceContainerLowest, const Color(0xFFFFFFFF));
      expect(scheme.surfaceContainerHighest, const Color(0xFFD3E4FE));
      expect(scheme.onSurfaceVariant, const Color(0xFF3E484D));
      expect(scheme.outline, const Color(0xFF6E797E));
      expect(scheme.outlineVariant, const Color(0xFFBDC8CE));
      expect(scheme.inversePrimary, const Color(0xFF6CD3F7));
    });

    test('dark scheme matches the design tokens', () {
      final scheme = AppTheme.dark.colorScheme;

      expect(scheme.brightness, Brightness.dark);
      expect(scheme.primary, const Color(0xFF6CD3F7));
      expect(scheme.onPrimary, const Color(0xFF003543));
      expect(scheme.primaryContainer, const Color(0xFF269DBE));
      expect(scheme.secondary, const Color(0xFFB7C4FF));
      expect(scheme.secondaryContainer, const Color(0xFF0040CB));
      expect(scheme.tertiary, const Color(0xFFFFB873));
      expect(scheme.error, const Color(0xFFFFB4AB));
      expect(scheme.surface, const Color(0xFF031427));
      expect(scheme.onSurface, const Color(0xFFD3E4FE));
      expect(scheme.surfaceContainerLowest, const Color(0xFF000F21));
      expect(scheme.surfaceContainerHighest, const Color(0xFF26364A));
      expect(scheme.onSurfaceVariant, const Color(0xFFBDC8CE));
      expect(scheme.outline, const Color(0xFF879298));
      expect(scheme.outlineVariant, const Color(0xFF3E484D));
      expect(scheme.inversePrimary, const Color(0xFF006780));
    });

    test('accent tokens are exposed through the theme extension', () {
      final light = AppTheme.light.azurea;
      final dark = AppTheme.dark.azurea;

      expect(light.turquoiseAccent, const Color(0xFF06B6D4));
      expect(light.azureAccent, const Color(0xFF2563EB));
      expect(light.primary80, const Color(0xFF6CD3F7));
      expect(light.primary95, const Color(0xFFDDF4FF));
      expect(light.secondary95, const Color(0xFFEFEFFF));
      expect(light.surfaceVariant, const Color(0xFFD9E4EA));
      expect(dark.surfaceVariant, const Color(0xFF3E484D));
    });
  });

  group('typography', () {
    void expectStyle(
      TextStyle? style, {
      required String family,
      required double size,
      required FontWeight weight,
      required double lineHeight,
      required double letterSpacing,
    }) {
      expect(style, isNotNull);
      expect(style!.fontFamily, family);
      expect(style.fontSize, size);
      expect(style.fontWeight, weight);
      expect(style.fontSize! * style.height!, closeTo(lineHeight, 0.001));
      expect(style.letterSpacing, letterSpacing);
    }

    const display = 'Wix Madefor Display';
    const body = 'Instrument Sans';
    final text = AppTheme.light.textTheme;

    test('headings use Wix Madefor Display with the mobile sizes', () {
      expectStyle(
        text.displayLarge,
        family: display,
        size: 28,
        weight: FontWeight.w700,
        lineHeight: 34,
        letterSpacing: -0.4,
      );
      expectStyle(
        text.headlineLarge,
        family: display,
        size: 24,
        weight: FontWeight.w700,
        lineHeight: 30,
        letterSpacing: -0.25,
      );
      expectStyle(
        text.headlineMedium,
        family: display,
        size: 20,
        weight: FontWeight.w600,
        lineHeight: 26,
        letterSpacing: -0.2,
      );
    });

    test('titles, body and labels use Instrument Sans', () {
      final expected = <(TextStyle?, double, FontWeight, double, double)>[
        (text.titleLarge, 18, FontWeight.w600, 24, -0.1),
        (text.titleMedium, 15, FontWeight.w600, 20, 0),
        (text.titleSmall, 14, FontWeight.w600, 18, 0),
        (text.bodyLarge, 16, FontWeight.w400, 24, 0),
        (text.bodyMedium, 14, FontWeight.w400, 20, 0),
        (text.bodySmall, 12, FontWeight.w400, 16, 0.1),
        (text.labelLarge, 14, FontWeight.w600, 18, 0.1),
        (text.labelMedium, 12, FontWeight.w500, 16, 0.2),
        (text.labelSmall, 11, FontWeight.w500, 14, 0.2),
      ];

      for (final (style, size, weight, lineHeight, spacing) in expected) {
        expectStyle(
          style,
          family: body,
          size: size,
          weight: weight,
          lineHeight: lineHeight,
          letterSpacing: spacing,
        );
      }
    });

    test('counters use Source Code Pro with tabular figures', () {
      final mono = AppTheme.light.azurea.mono;

      expectStyle(
        mono,
        family: 'Source Code Pro',
        size: 12,
        weight: FontWeight.w500,
        lineHeight: 16,
        letterSpacing: 0,
      );
      expect(mono.fontFeatures, contains(const FontFeature.tabularFigures()));
    });

    test('wide variants keep the non-mobile sizes', () {
      expect(AppTypography.displayLargeWide.fontSize, 36);
      expect(AppTypography.headlineLargeWide.fontSize, 34);
    });

    test('text takes the on-surface color of each scheme', () {
      expect(
        AppTheme.light.textTheme.bodyMedium!.color,
        AppTheme.light.colorScheme.onSurface,
      );
      expect(
        AppTheme.dark.textTheme.bodyMedium!.color,
        AppTheme.dark.colorScheme.onSurface,
      );
    });
  });

  test('spacing, radius and motion match the design tokens', () {
    expect(
      [
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.section,
        AppSpacing.pageMargin,
      ],
      [4, 8, 12, 16, 24, 32, 16],
    );
    expect(
      [AppRadius.sm, AppRadius.base, AppRadius.md, AppRadius.lg, AppRadius.xl],
      [6, 12, 14, 16, 24],
    );
    expect(AppMotion.stateChange, const Duration(milliseconds: 120));
    expect(AppMotion.surfaceEnter, const Duration(milliseconds: 220));
    expect(AppMotion.surfaceExit, const Duration(milliseconds: 150));
    expect(AppMotion.surfaceEnterCurve, const Cubic(0.2, 0, 0, 1));
    expect(AppMotion.surfaceExitCurve, const Cubic(0.3, 0, 1, 1));
  });

  group('depth', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      test('${theme.brightness.name} theme uses no shadows or tint', () {
        expect(theme.colorScheme.shadow.a, 0);
        expect(theme.colorScheme.surfaceTint.a, 0);
        expect(theme.appBarTheme.elevation, 0);
        expect(theme.appBarTheme.scrolledUnderElevation, 0);
        expect(theme.cardTheme.elevation, 0);
        expect(theme.navigationBarTheme.elevation, 0);
        expect(theme.bottomSheetTheme.elevation, 0);
        expect(theme.dialogTheme.elevation, 0);
        expect(
          theme.azurea.hairline,
          theme.colorScheme.outlineVariant.withValues(
            alpha: AzureaTokens.hairlineOpacity,
          ),
        );
      });
    }
  });

  group('theme preview screen', () {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      testWidgets('renders in the ${theme.brightness.name} theme', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ThemePreviewScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Renkler'), findsOneWidget);

        await tester.scrollUntilVisible(find.text('Temel denetimler'), 400);
        expect(tester.takeException(), isNull);
        expect(find.text('Paylaş'), findsOneWidget);
      });
    }
  });
}
