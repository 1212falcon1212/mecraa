import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_motion.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'pressable_scale.dart';

/// Where the viewer stands with another user. Network connections are
/// two-sided: a request must be accepted before the two are connected.
enum NetworkConnectionStatus {
  /// No relation; the viewer can send a request.
  none,

  /// The viewer sent a request that is still pending.
  requestSent,

  /// The other user sent a request the viewer can accept.
  requestReceived,

  /// Request accepted; the two are connected.
  connected,
}

/// Compact pill showing the connection state and its next action.
class ConnectionButton extends StatelessWidget {
  const ConnectionButton({super.key, required this.status, this.onPressed});

  final NetworkConnectionStatus status;

  /// Called on tap in any state; the caller decides what the tap means
  /// (send, withdraw, accept or disconnect). Null disables the button.
  final VoidCallback? onPressed;

  static String labelFor(
    AppLocalizations l10n,
    NetworkConnectionStatus status,
  ) {
    return switch (status) {
      NetworkConnectionStatus.none => l10n.connectionConnect,
      NetworkConnectionStatus.requestSent => l10n.connectionRequestSent,
      NetworkConnectionStatus.requestReceived => l10n.connectionAccept,
      NetworkConnectionStatus.connected => l10n.connectionDisconnect,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Actions that move the relation forward are emphasised; settled or
    // waiting states stay quiet.
    final (background, foreground) = switch (status) {
      NetworkConnectionStatus.none || NetworkConnectionStatus.requestReceived =>
        (scheme.primary, scheme.onPrimary),
      NetworkConnectionStatus.requestSent => (
        scheme.surfaceContainerLow,
        scheme.onSurfaceVariant,
      ),
      NetworkConnectionStatus.connected => (
        scheme.surfaceContainerLow,
        scheme.primary,
      ),
    };

    return PressableScale(
      enabled: onPressed != null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          customBorder: AppRadius.full,
          child: AnimatedContainer(
            duration: AppMotion.stateChange,
            curve: AppMotion.stateChangeCurve,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            decoration: ShapeDecoration(
              color: background,
              shape: AppRadius.full,
            ),
            child: Text(
              labelFor(AppLocalizations.of(context), status),
              style: theme.textTheme.labelMedium?.copyWith(color: foreground),
            ),
          ),
        ),
      ),
    );
  }
}
