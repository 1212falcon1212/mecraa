import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/conversation.dart';
import 'messaging_controllers.dart';

/// The small mark next to someone who is online.
class OnlineDot extends StatelessWidget {
  const OnlineDot({super.key});

  static const double _size = 8;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: l10n.presenceOnline,
      child: Container(
        width: _size,
        height: _size,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.tertiary,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

/// The sheet where the user shows or hides their own presence.
Future<void> showPresenceSettings(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (context) => const _PresenceSettings(),
  );
}

class _PresenceSettings extends ConsumerStatefulWidget {
  const _PresenceSettings();

  @override
  ConsumerState<_PresenceSettings> createState() => _PresenceSettingsState();
}

class _PresenceSettingsState extends ConsumerState<_PresenceSettings> {
  bool _saving = false;
  bool _failed = false;

  Future<void> _set(bool visible) async {
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await ref.read(presenceProvider.notifier).setVisible(visible);
    } on MessagingFailure {
      if (mounted) setState(() => _failed = true);
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final presence = ref.watch(presenceProvider).value;

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SwitchListTile(
            value: presence?.visible ?? true,
            title: Text(l10n.presenceShow),
            subtitle: Text(l10n.presenceShowHint),
            onChanged: presence == null || _saving ? null : _set,
          ),
          if (_failed)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(
                l10n.presenceError,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
