import 'package:flutter/widgets.dart';

/// Bounded, fast durations for Fast Clay interactions and compositor transitions
/// (ADR-0001).
class ClayDurations {
  const ClayDurations._();

  static const press = Duration(milliseconds: 90);
  static const popoverReverse = Duration(milliseconds: 100);
  static const hover = Duration(milliseconds: 110);
  static const popover = Duration(milliseconds: 120);
  static const labelSwitch = Duration(milliseconds: 120);
  static const modal = Duration(milliseconds: 130);
  static const control = Duration(milliseconds: 130);
  static const toastEnter = Duration(milliseconds: 130);
  static const crossfade = Duration(milliseconds: 140);
  static const toast = Duration(seconds: 3);
}

/// Reduced-motion setting for the Fast Clay kit.
class ClayMotion {
  const ClayMotion({required this.enabled});

  final bool enabled;

  static ClayMotion of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<ClayMotionScope>();
    if (scope != null) return scope.motion;
    final disabled = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return ClayMotion(enabled: !disabled);
  }
}

/// Wraps the application and exposes [ClayMotion.of] respecting OS/browser
/// `prefers-reduced-motion` (`MediaQuery.disableAnimations`).
class ClayMotionScope extends InheritedWidget {
  const ClayMotionScope({
    super.key,
    required this.motion,
    required super.child,
  });

  final ClayMotion motion;

  static Widget fromMediaQuery({required Widget child}) {
    return Builder(
      builder: (context) {
        final disabled =
            MediaQuery.maybeOf(context)?.disableAnimations ?? false;
        return ClayMotionScope(
          motion: ClayMotion(enabled: !disabled),
          child: child,
        );
      },
    );
  }

  @override
  bool updateShouldNotify(ClayMotionScope oldWidget) =>
      oldWidget.motion.enabled != motion.enabled;
}
