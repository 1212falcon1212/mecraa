import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/pressable_scale.dart';
import '../../../l10n/app_localizations.dart';
import '../data/messaging_repository.dart';
import '../domain/conversation.dart';
import 'messaging_messages.dart';

/// The "Mesaj Gönder" button on another user's profile.
class MessageAction extends ConsumerStatefulWidget {
  const MessageAction({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<MessageAction> createState() => _MessageActionState();
}

class _MessageActionState extends ConsumerState<MessageAction> {
  bool _busy = false;

  Future<void> _open() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final conversation = await ref
          .read(messagingRepositoryProvider)
          .open(widget.userId);
      if (!mounted) return;
      await context.push(AppRoutes.chat(conversation.id), extra: conversation);
    } on MessagingFailure catch (failure) {
      messenger.showSnackBar(
        SnackBar(content: Text(messagingFailureMessage(l10n, failure))),
      );
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Shaped like the Network button it sits next to.
    return PressableScale(
      enabled: !_busy,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _busy ? null : _open,
          customBorder: AppRadius.full,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            decoration: ShapeDecoration(
              color: scheme.surfaceContainerLow,
              shape: AppRadius.full,
            ),
            child: Text(
              AppLocalizations.of(context).profileMessage,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.primary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}
