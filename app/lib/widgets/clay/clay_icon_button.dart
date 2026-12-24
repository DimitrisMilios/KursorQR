import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import 'clay_decoration.dart';
import 'clay_pressable.dart';

/// Square or pill clay icon button. Replaces every Material [IconButton].
class ClayIconButton extends StatelessWidget {
  const ClayIconButton({
    super.key,
    this.icon,
    this.image,
    this.onPressed,
    this.tooltip,
    this.size = 40,
    this.iconSize = 20,
    this.active = false,
    this.iconColor,
    this.color = AppColors.clay,
    this.radius = AppDimensions.radiusClaySm,
    this.flat = false,
    this.danger = false,
    this.busy = false,
  }) : assert(icon != null || image != null);

  final IconData? icon;
  final Widget? image;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final double iconSize;
  final bool active;
  final Color? iconColor;
  final Color color;
  final double radius;
  final bool flat;
  final bool danger;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final muted = !enabled && !busy;
    final baseColor = muted
        ? AppColors.textMuted
        : (iconColor ?? (danger ? AppColors.coralDeep : AppColors.textPrimary));

    final raisedDecoration = ClayDecoration(
      color: muted ? AppColors.clayDeep : color,
      radius: radius,
      depth: 4,
      lift: 8,
      shadowOpacity: muted ? 0 : 0.16,
    );
    final activeDecoration = ClayDecoration.well(
      color: AppColors.clayDeep,
      radius: radius,
      depth: 4,
    );

    Widget button = ClayPressable(
      onTap: enabled ? onPressed : null,
      enabled: enabled,
      builder: (context, hover, press, _) {
        final hovered = enabled && hover > 0.5;
        final resolvedIconColor = active
            ? AppColors.primary
            : (hovered
                ? (danger ? AppColors.coral : AppColors.primary)
                : baseColor);

        final Decoration deco;
        if (active) {
          deco = activeDecoration;
        } else if (flat) {
          deco = BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            color: hovered
                ? (danger ? AppColors.coral : AppColors.mint)
                    .withValues(alpha: 0.45)
                : Colors.transparent,
          );
        } else {
          deco = raisedDecoration;
        }

        return Transform.scale(
          scale: 1 - 0.05 * press.clamp(0, 1),
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: deco,
            child: busy
                ? SizedBox(
                    width: iconSize * 0.85,
                    height: iconSize * 0.85,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: resolvedIconColor,
                    ),
                  )
                : image ??
                    Icon(icon, size: iconSize, color: resolvedIconColor),
          ),
        );
      },
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      button = Tooltip(message: tooltip!, child: button);
    }
    return RepaintBoundary(child: button);
  }
}
