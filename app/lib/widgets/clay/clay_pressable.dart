import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/motion/clay_motion.dart';
import 'jelly_transform.dart';

/// Shared pointer interaction layer for Fast Clay controls (ADR-0001):
/// fast bounded ease-out hover/press values, pointer cursor, zero Material
/// ink splashes, and zero lingering unbounded spring tails.
class ClayPressable extends StatefulWidget {
  const ClayPressable({
    super.key,
    required this.builder,
    this.child,
    this.onTap,
    this.onLongPress,
    this.onTapDown,
    this.enabled = true,
    this.enableHover = true,
    this.squash,
    this.surfaceRipple = false,
    this.jelly,
    this.cursor = SystemMouseCursors.click,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget Function(
    BuildContext context,
    double hover,
    double press,
    Widget? child,
  ) builder;
  final Widget? child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final GestureTapDownCallback? onTapDown;
  final bool enabled;
  final bool enableHover;
  final double? squash;
  final bool surfaceRipple;
  final JellyController? jelly;
  final MouseCursor cursor;
  final HitTestBehavior behavior;

  @override
  State<ClayPressable> createState() => _ClayPressableState();
}

class _ClayPressableState extends State<ClayPressable>
    with TickerProviderStateMixin {
  static const Duration _hoverDuration = Duration(milliseconds: 110);
  static const Duration _pressDuration = Duration(milliseconds: 90);

  final _Tick _tick = _Tick();
  AnimationController? _hoverController;
  AnimationController? _pressController;

  AnimationController get _hover => _hoverController ??= AnimationController(
        vsync: this,
        duration: _hoverDuration,
      )..addListener(_tick.ping);

  AnimationController get _press => _pressController ??= AnimationController(
        vsync: this,
        duration: _pressDuration,
      )..addListener(_tick.ping);

  @override
  void dispose() {
    _hoverController?.dispose();
    _pressController?.dispose();
    _tick.dispose();
    super.dispose();
  }

  bool get _motionEnabled => ClayMotion.of(context).enabled;

  bool get _interactive =>
      widget.enabled && (widget.onTap != null || widget.onLongPress != null);

  void _drive(AnimationController ctrl, double target) {
    if (!_motionEnabled) {
      ctrl.value = target;
      return;
    }
    ctrl.animateTo(target, curve: Curves.easeOut);
  }

  void _onEnter(PointerEnterEvent _) {
    if (!widget.enabled || !widget.enableHover) return;
    _drive(_hover, 1);
  }

  void _onExit(PointerExitEvent _) {
    if (_hoverController == null) return;
    _drive(_hover, 0);
  }

  void _down(TapDownDetails d) {
    if (!_interactive) return;
    _drive(_press, 1);
    widget.onTapDown?.call(d);
  }

  void _up() {
    if (_pressController == null) return;
    _drive(_press, 0);
  }

  @override
  Widget build(BuildContext context) {
    final content = AnimatedBuilder(
      animation: _tick,
      child: widget.child,
      builder: (context, child) {
        final h = widget.enableHover
            ? Curves.easeOut.transform(_hoverController?.value ?? 0)
            : 0.0;
        final p = Curves.easeOut.transform(_pressController?.value ?? 0);
        return widget.builder(context, h, p, child);
      },
    );

    return MouseRegion(
      cursor: _interactive ? widget.cursor : MouseCursor.defer,
      onEnter: widget.enableHover ? _onEnter : null,
      onExit: widget.enableHover ? _onExit : null,
      child: GestureDetector(
        behavior: widget.behavior,
        onTapDown: _down,
        onTapUp: (_) => _up(),
        onTapCancel: _up,
        onTap: _interactive ? widget.onTap : null,
        onLongPress: _interactive ? widget.onLongPress : null,
        child: content,
      ),
    );
  }
}

class _Tick extends ChangeNotifier {
  void ping() => notifyListeners();
}
