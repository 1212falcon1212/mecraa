import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/sheet_header.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/app_notification.dart';
import 'notifications_controllers.dart';

/// Opens the switches for the kinds of push notification.
Future<void> showNotificationSettings(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => const NotificationSettingsSheet(),
  );
}

class NotificationSettingsSheet extends ConsumerStatefulWidget {
  const NotificationSettingsSheet({super.key});

  @override
  ConsumerState<NotificationSettingsSheet> createState() =>
      _NotificationSettingsSheetState();
}

class _NotificationSettingsSheetState
    extends ConsumerState<NotificationSettingsSheet> {
  bool _saving = false;
  bool _failed = false;

  Future<void> _set(PushTopic topic, bool on) async {
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await ref
          .read(notificationPreferencesProvider.notifier)
          .set(topic, on: on);
    } on NotificationFailure {
      if (mounted) setState(() => _failed = true);
    }
    if (mounted) setState(() => _saving = false);
  }

  static String _title(AppLocalizations l10n, PushTopic topic) {
    return switch (topic) {
      PushTopic.likes => l10n.notificationTopicLikes,
      PushTopic.comments => l10n.notificationTopicComments,
      PushTopic.shares => l10n.notificationTopicShares,
      PushTopic.connections => l10n.notificationTopicConnections,
      PushTopic.messages => l10n.notificationTopicMessages,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final preferences = ref.watch(notificationPreferencesProvider);
    final current = preferences.value;

    final Widget body;
    if (current == null) {
      body = Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: preferences.hasError
            ? SheetMessage(
                icon: Icons.cloud_off_outlined,
                title: l10n.notificationSettingsLoadError,
                action: TextButton(
                  onPressed: () =>
                      ref.invalidate(notificationPreferencesProvider),
                  child: Text(l10n.locationRetry),
                ),
              )
            : const Center(child: CircularProgressIndicator()),
      );
    } else {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.pageMargin,
              vertical: AppSpacing.sm,
            ),
            child: Text(
              l10n.notificationSettingsHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final topic in PushTopic.values)
            SwitchListTile(
              value: current.wants(topic),
              title: Text(_title(l10n, topic)),
              onChanged: _saving ? null : (on) => _set(topic, on),
            ),
          if (_failed)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(
                l10n.notificationSettingsError,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
        ],
      );
    }

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(title: l10n.notificationSettings),
          body,
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}
