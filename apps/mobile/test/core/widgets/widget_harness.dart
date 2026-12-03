import 'package:flutter/material.dart';
import 'package:mecraa/core/theme/app_theme.dart';
import 'package:mecraa/l10n/app_localizations.dart';

/// Wraps [child] with the app theme and localizations for widget tests.
Widget harness(Widget child, {ThemeData? theme, bool scaffold = true}) {
  return MaterialApp(
    theme: theme ?? AppTheme.light,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: scaffold ? Scaffold(body: Center(child: child)) : child,
  );
}
