import 'package:flutter/widgets.dart';

import '../theme/app_motion.dart';

/// Shrinks its child slightly while a pointer is down (design system
/// `state-change`: transform only, 120 ms). It does not handle taps itself;
/// the child stays responsible for gestures.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.pressedScale = defaultPressedScale,
    this.enabled = true,
  });

  static const double defaultPressedScale = 0.95;
  static const double iconPressedScale = 0.9;

  final Widget child;
  final double pressedScale;
  final bool enabled;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _set(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1,
        duration: AppMotion.stateChange,
        curve: AppMotion.stateChangeCurve,
        child: widget.child,
      ),
    );
  }
}
