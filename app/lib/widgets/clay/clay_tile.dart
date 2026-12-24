import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import 'clay_decoration.dart';
import 'clay_pressable.dart';

/// Selectable interactive clay tile (replaces ChoiceChip & ActionChip).
/// Uses crisp instant selection swap, GPU-only press scale, and
/// [RepaintBoundary] isolation.
class ClayTile extends StatelessWidget {
  const ClayTile({
    super.key,
    required this.child,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    this.radius = AppDimensions.radiusClaySm,
    this.selectedColor = AppColors.gold,
    this.idleColor = AppColors.clayDeep,
    this.width,
    this.height,
    this.alignment,
  });

  final Widget child;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color selectedColor;
  final Color? idleColor;
  final double? width;
  final double? height;
  final AlignmentGeometry? alignment;

  @override
  Widget build(BuildContext context) {
    final isGold = selectedColor == AppColors.gold;
    final selectedDeco = ClayDecoration(
      color: selectedColor,
      radius: radius,
      depth: 4,
      lift: 10,
      shadowOpacity: 0.18,
      highlightColor: isGold ? AppColors.goldLight : AppColors.clayLight,
      shadeColor: isGold ? AppColors.goldDeep : AppColors.clayShade,
      highlightOpacity: isGold ? 0.7 : 0.9,
      shadeOpacity: isGold ? 0.45 : 0.16,
    );
    final idleDeco = idleColor == null
        ? selectedDeco.hidden
        : ClayDecoration(
            color: idleColor!,
            radius: radius,
            depth: 3,
            lift: 4,
            shadowOpacity: 0.08,
          );

    return RepaintBoundary(
      child: ClayPressable(
        onTap: onTap,
        onLongPress: onLongPress,
        cursor: onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
        child: child,
        builder: (context, hover, press, child) {
          final hovered = !selected && hover > 0.5 && onTap != null;
          final deco = selected
              ? selectedDeco
              : (hovered && idleColor != null
                  ? idleDeco.copyWith(
                      color: Color.lerp(idleColor!, AppColors.mint, 0.55),
                    )
                  : idleDeco);
          return Transform.scale(
            scale: 1 - 0.04 * press.clamp(0, 1),
            child: Container(
              width: width,
              height: height,
              alignment: alignment,
              padding: padding,
              decoration: deco,
              child: child,
            ),
          );
        },
      ),
    );
  }
}
