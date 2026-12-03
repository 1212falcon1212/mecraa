import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/env.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/domain/tr_phone.dart';
import '../../auth/presentation/session_controller.dart';
import '../../location/presentation/location_messages.dart';
import '../domain/health_status.dart';
import 'health_controller.dart';

class HealthScreen extends ConsumerWidget {
  const HealthScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final health = ref.watch(healthStatusProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.healthTitle),
        actions: [
          IconButton(
            tooltip: l10n.devOpenProfile,
            icon: const Icon(Icons.person_search_outlined),
            onPressed: () => _openProfile(context),
          ),
          IconButton(
            tooltip: l10n.healthOpenComponentGallery,
            icon: const Icon(Icons.widgets_outlined),
            onPressed: () => context.push(AppRoutes.componentGallery),
          ),
          IconButton(
            tooltip: l10n.healthOpenThemePreview,
            icon: const Icon(Icons.palette_outlined),
            onPressed: () => context.push(AppRoutes.themePreview),
          ),
          IconButton(
            tooltip: l10n.authLogout,
            icon: const Icon(Icons.logout),
            onPressed: () =>
                ref.read(sessionControllerProvider.notifier).signOut(),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.pageMargin),
            child: switch (health) {
              AsyncData(:final value) => _HealthResult(status: value),
              AsyncError() => _HealthMessage(
                icon: Icons.cloud_off_outlined,
                isError: true,
                title: l10n.healthUnreachable,
              ),
              _ => _HealthLoading(label: l10n.healthChecking),
            },
          ),
        ),
      ),
    );
  }
}

/// Until the feed and search exist this is the only way to reach another
/// user's profile.
Future<void> _openProfile(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final controller = TextEditingController();
  final username = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.devOpenProfile),
      content: TextField(
        controller: controller,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        textCapitalization: TextCapitalization.none,
        decoration: InputDecoration(
          labelText: l10n.devOpenProfileField,
          prefixText: '@',
        ),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.devOpenProfileCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(controller.text),
          child: Text(l10n.devOpenProfileSubmit),
        ),
      ],
    ),
  );
  final trimmed = username?.trim() ?? '';
  if (trimmed.isEmpty || !context.mounted) return;
  await context.push(AppRoutes.userProfile(trimmed));
}

class _HealthLoading extends StatelessWidget {
  const _HealthLoading({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.lg,
      children: [const CircularProgressIndicator(), Text(label)],
    );
  }
}

class _HealthResult extends StatelessWidget {
  const _HealthResult({required this.status});

  final HealthStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return _HealthMessage(
      icon: status.isOk ? Icons.check_circle_outline : Icons.error_outline,
      isError: !status.isOk,
      title: status.isOk ? l10n.healthOk : l10n.healthUnavailable,
      detail: status.isDatabaseUp
          ? l10n.healthDatabaseUp
          : l10n.healthDatabaseDown,
    );
  }
}

class _HealthMessage extends ConsumerWidget {
  const _HealthMessage({
    required this.icon,
    required this.isError,
    required this.title,
    this.detail,
  });

  final IconData icon;
  final bool isError;
  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final accent = isError
        ? theme.colorScheme.error
        : theme.colorScheme.primary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.sm,
      children: [
        Icon(icon, color: accent, size: theme.textTheme.displayLarge?.fontSize),
        Text(
          title,
          style: theme.textTheme.titleLarge,
          textAlign: TextAlign.center,
        ),
        if (detail case final detail?)
          Text(detail, style: theme.textTheme.bodyMedium),
        Text(
          l10n.healthApiAddress(Env.apiBaseUrl),
          style: theme.textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
        if (ref.watch(sessionControllerProvider).value case final user?) ...[
          Text(
            l10n.authSignedInAs(TrPhone.display(user.phone)),
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          if (user.district case final district?)
            Text(
              l10n.locationCurrentDistrict(districtLabel(l10n, district)),
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
        ],
        const SizedBox(height: AppSpacing.sm),
        FilledButton.tonalIcon(
          onPressed: () => ref.invalidate(healthStatusProvider),
          icon: const Icon(Icons.refresh),
          label: Text(l10n.healthRetry),
        ),
      ],
    );
  }
}
