import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import 'clay_decoration.dart';
import 'clay_pressable.dart';

/// Fast Clay card wrapped in a [RepaintBoundary]. Visually static on pointer
/// hover by default (`hoverLift = false`) so mouse-wheel scrolling triggers
/// zero card hover repaints.
class ClayCard extends StatelessWidget {
  const ClayCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppDimensions.cardPadding),
    this.radius = AppDimensions.radiusClayLg,
    this.lift = AppDimensions.clayLift,
    this.color = AppColors.clay,
    this.width,
    this.height,
    this.clipBehavior = Clip.none,
    this.hoverBuilder,
    this.emphasised = false,
    this.hoverLift = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double radius;
  final double lift;
  final Color color;
  final double? width;
  final double? height;
  final Clip clipBehavior;
  final Widget Function(BuildContext context, double hover, Widget child)?
      hoverBuilder;
  final bool emphasised;
  final bool hoverLift;

  @override
  Widget build(BuildContext context) {
    final baseLift = emphasised ? lift + 4 : lift;
    final decoration = ClayDecoration(
      color: color,
      radius: radius,
      depth: AppDimensions.clayDepth,
      lift: baseLift,
      shadowOpacity: 0.18,
    );

    if (onTap == null && !hoverLift) {
      final inner =
          hoverBuilder != null ? hoverBuilder!(context, 0.0, child) : child;
      return RepaintBoundary(
        child: Container(
          width: width,
          height: height,
          padding: padding,
          clipBehavior: clipBehavior,
          decoration: decoration,
          child: inner,
        ),
      );
    }

    return RepaintBoundary(
      child: ClayPressable(
        onTap: onTap,
        enabled: hoverLift || onTap != null,
        enableHover: hoverLift,
        cursor: onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
        child: child,
        builder: (context, hover, press, child) {
          final h = hoverLift ? hover.clamp(0.0, 1.0) : 0.0;
          final p = press.clamp(0.0, 1.0);
          Widget inner = child!;
          if (hoverBuilder != null) inner = hoverBuilder!(context, h, inner);
          final surface = Container(
            width: width,
            height: height,
            padding: padding,
            clipBehavior: clipBehavior,
            decoration: decoration,
            child: inner,
          );
          if (h == 0 && p == 0) return surface;
          return Transform.scale(
            scale: 1 + 0.012 * h - 0.025 * p,
            child: surface,
          );
        },
      ),
    );
  }
}
