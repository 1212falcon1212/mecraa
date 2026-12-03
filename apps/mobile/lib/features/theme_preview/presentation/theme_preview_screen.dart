import 'package:flutter/material.dart';

import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/azurea_tokens.dart';
import '../../../l10n/app_localizations.dart';

/// Developer-facing screen that renders the Azurea tokens as applied by the
/// theme. Token names are identifiers, not UI copy, so they are not localized.
class ThemePreviewScreen extends StatelessWidget {
  const ThemePreviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final tokens = theme.azurea;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.themePreviewTitle)),
      body: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.pageMargin,
          vertical: AppSpacing.xl,
        ),
        children: [
          _Section(
            title: l10n.themePreviewColors,
            child: _SwatchGrid(
              swatches: [
                ('primary', scheme.primary, scheme.onPrimary),
                (
                  'primary-container',
                  scheme.primaryContainer,
                  scheme.onPrimaryContainer,
                ),
                ('secondary', scheme.secondary, scheme.onSecondary),
                (
                  'secondary-container',
                  scheme.secondaryContainer,
                  scheme.onSecondaryContainer,
                ),
                ('tertiary', scheme.tertiary, scheme.onTertiary),
                (
                  'tertiary-container',
                  scheme.tertiaryContainer,
                  scheme.onTertiaryContainer,
                ),
                ('error', scheme.error, scheme.onError),
                (
                  'error-container',
                  scheme.errorContainer,
                  scheme.onErrorContainer,
                ),
                ('surface', scheme.surface, scheme.onSurface),
                (
                  'surface-container-lowest',
                  scheme.surfaceContainerLowest,
                  scheme.onSurface,
                ),
                (
                  'surface-container-low',
                  scheme.surfaceContainerLow,
                  scheme.onSurface,
                ),
                (
                  'surface-container',
                  scheme.surfaceContainer,
                  scheme.onSurface,
                ),
                (
                  'surface-container-high',
                  scheme.surfaceContainerHigh,
                  scheme.onSurface,
                ),
                (
                  'surface-container-highest',
                  scheme.surfaceContainerHighest,
                  scheme.onSurface,
                ),
                (
                  'surface-variant',
                  tokens.surfaceVariant,
                  scheme.onSurfaceVariant,
                ),
                ('outline', scheme.outline, scheme.surface),
                ('outline-variant', scheme.outlineVariant, scheme.onSurface),
                (
                  'inverse-surface',
                  scheme.inverseSurface,
                  scheme.onInverseSurface,
                ),
              ],
            ),
          ),
          _Section(
            title: l10n.themePreviewAccents,
            child: _SwatchGrid(
              swatches: [
                ('turquoise-accent', tokens.turquoiseAccent, null),
                ('azure-accent', tokens.azureAccent, null),
                ('primary-80', tokens.primary80, null),
                ('primary-95', tokens.primary95, null),
                ('secondary-95', tokens.secondary95, null),
              ],
            ),
          ),
          _Section(
            title: l10n.themePreviewTypography,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.md,
              children: [
                for (final (name, style) in [
                  ('display-lg', AppTypography.displayLargeWide),
                  ('display-lg-mobile', text.displayLarge),
                  ('headline-lg', AppTypography.headlineLargeWide),
                  ('headline-lg-mobile', text.headlineLarge),
                  ('headline-md', text.headlineMedium),
                  ('title-lg', text.titleLarge),
                  ('title-md', text.titleMedium),
                  ('title-sm', text.titleSmall),
                  ('body-lg', text.bodyLarge),
                  ('body-md', text.bodyMedium),
                  ('body-sm', text.bodySmall),
                  ('label-lg', text.labelLarge),
                  ('label-md', text.labelMedium),
                  ('label-sm', text.labelSmall),
                ])
                  _TypeSample(
                    name: name,
                    style: style,
                    sample: l10n.themePreviewSampleText,
                  ),
                _TypeSample(
                  name: 'mono-sm',
                  style: tokens.mono,
                  sample: l10n.themePreviewSampleCounter,
                ),
              ],
            ),
          ),
          _Section(
            title: l10n.themePreviewSpacing,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.sm,
              children: [
                for (final (name, value) in const [
                  ('gutter-xs', AppSpacing.xs),
                  ('gutter-sm', AppSpacing.sm),
                  ('gutter-md', AppSpacing.md),
                  ('gutter-lg', AppSpacing.lg),
                  ('gutter-xl', AppSpacing.xl),
                  ('section', AppSpacing.section),
                  ('page-margin', AppSpacing.pageMargin),
                ])
                  Row(
                    spacing: AppSpacing.md,
                    children: [
                      Container(
                        width: value,
                        height: AppSpacing.lg,
                        color: scheme.primary,
                      ),
                      Text('$name · ${value.toInt()}', style: tokens.mono),
                    ],
                  ),
              ],
            ),
          ),
          _Section(
            title: l10n.themePreviewRadius,
            child: Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.md,
              children: [
                for (final (name, shape) in const <(String, ShapeBorder)>[
                  ('sm', RoundedRectangleBorder(borderRadius: AppRadius.smAll)),
                  (
                    'DEFAULT',
                    RoundedRectangleBorder(borderRadius: AppRadius.baseAll),
                  ),
                  ('md', RoundedRectangleBorder(borderRadius: AppRadius.mdAll)),
                  ('lg', RoundedRectangleBorder(borderRadius: AppRadius.lgAll)),
                  ('xl', RoundedRectangleBorder(borderRadius: AppRadius.xlAll)),
                  ('full', AppRadius.full),
                ])
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.xl,
                    ),
                    decoration: ShapeDecoration(
                      color: scheme.surfaceContainerHigh,
                      shape: shape,
                    ),
                    child: Text(name, style: tokens.mono),
                  ),
              ],
            ),
          ),
          _Section(
            title: l10n.themePreviewControls,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.lg,
              children: [
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton(
                      onPressed: () {},
                      child: Text(l10n.themePreviewPrimaryAction),
                    ),
                    OutlinedButton(
                      onPressed: () {},
                      child: Text(l10n.themePreviewSecondaryAction),
                    ),
                    TextButton(
                      onPressed: () {},
                      child: Text(l10n.themePreviewTextAction),
                    ),
                  ],
                ),
                TextField(
                  decoration: InputDecoration(
                    hintText: l10n.themePreviewInputHint,
                  ),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSpacing.md,
                      children: [
                        Text(l10n.themePreviewCardBody, style: text.bodyMedium),
                        const Divider(),
                        Text(
                          l10n.themePreviewSampleCounter,
                          style: tokens.mono,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.lg,
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineMedium),
          child,
        ],
      ),
    );
  }
}

class _SwatchGrid extends StatelessWidget {
  const _SwatchGrid({required this.swatches});

  /// Token name, fill color and the color text takes on it. Decorative
  /// accents carry no text, so their foreground is null.
  final List<(String, Color, Color?)> swatches;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final (name, color, foreground) in swatches)
          FractionallySizedBox(
            widthFactor: 0.48,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xs,
              children: [
                Container(
                  height: AppSpacing.section + AppSpacing.xl,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: AppRadius.baseAll,
                    border: Border.all(color: theme.azurea.hairline),
                  ),
                  child: foreground == null
                      ? null
                      : Text(
                          'Aa',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: foreground,
                          ),
                        ),
                ),
                Text(name, style: theme.azurea.mono),
              ],
            ),
          ),
      ],
    );
  }
}

class _TypeSample extends StatelessWidget {
  const _TypeSample({
    required this.name,
    required this.style,
    required this.sample,
  });

  final String name;
  final TextStyle? style;
  final String sample;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: theme.azurea.mono),
        Text(
          sample,
          style: style?.copyWith(color: theme.colorScheme.onSurface),
        ),
      ],
    );
  }
}
