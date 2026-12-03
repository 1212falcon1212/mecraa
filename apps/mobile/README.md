# Mecraa Mobile

Flutter app (iOS, Android) using Riverpod, go_router and dio.

Setup and commands are documented in the [root README](../../README.md).

- `lib/core` — shared config, networking, routing, theme and widgets
- `lib/features/<feature>/{data,domain,presentation}` — feature-first layout
- `lib/l10n/app_tr.arb` — all UI strings; `flutter pub get` regenerates `app_localizations*.dart`
