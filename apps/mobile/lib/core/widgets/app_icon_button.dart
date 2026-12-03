import 'package:flutter/material.dart';

import '../theme/azurea_tokens.dart';
import 'pressable_scale.dart';

/// Circular icon action used in headers and toolbars.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onPressed,
    this.showDot = false,
    this.color,
  });

  final IconData icon;

  /// Accessibility label and tooltip.
  final String label;
  final VoidCallback? onPressed;

  /// Small turquoise dot for "something new" (e.g. unread notifications).
  final bool showDot;
  final Color? color;

  static const double size = 40;
  static const double _dotSize = 8;
  static const double _dotInset = 8;
  static const double _dotRingWidth = 2;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return PressableScale(
      pressedScale: PressableScale.iconPressedScale,
      enabled: onPressed != null,
      child: Stack(
        children: [
          IconButton(
            onPressed: onPressed,
            tooltip: label,
            icon: Icon(icon),
            color: color ?? scheme.onSurface,
            constraints: const BoxConstraints.tightFor(
              width: size,
              height: size,
            ),
            padding: EdgeInsets.zero,
          ),
          if (showDot)
            Positioned(
              top: _dotInset,
              right: _dotInset,
              child: IgnorePointer(
                child: Container(
                  width: _dotSize + _dotRingWidth * 2,
                  height: _dotSize + _dotRingWidth * 2,
                  decoration: BoxDecoration(
                    color: theme.azurea.turquoiseAccent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: scheme.surfaceContainerLowest,
                      width: _dotRingWidth,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
