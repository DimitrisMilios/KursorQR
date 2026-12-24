import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import 'clay_decoration.dart';
import 'clay_pressable.dart';

enum ClayButtonVariant { primary, gold, neutral, danger }

enum ClayButtonSize { compact, regular, large }

/// Tactile pill clay button using Fast Clay static decoration, GPU-only scale
/// press feedback, explicit muted disabled colors, and [RepaintBoundary].
class ClayButton extends StatelessWidget {
  const ClayButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.leading,
    this.variant = ClayButtonVariant.primary,
    this.size = ClayButtonSize.regular,
    this.expand = false,
    this.busy = false,
    this.busyLabel,
    this.ripple = false,
    this.textColor,
  });

  const ClayButton.primary({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.leading,
    this.size = ClayButtonSize.regular,
    this.expand = false,
    this.busy = false,
    this.busyLabel,
    this.ripple = false,
    this.textColor,
  }) : variant = ClayButtonVariant.primary;

  const ClayButton.gold({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.leading,
    this.size = ClayButtonSize.regular,
    this.expand = false,
    this.busy = false,
    this.busyLabel,
    this.ripple = false,
    this.textColor,
  }) : variant = ClayButtonVariant.gold;

  const ClayButton.neutral({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.leading,
    this.size = ClayButtonSize.regular,
    this.expand = false,
    this.busy = false,
    this.busyLabel,
    this.ripple = false,
    this.textColor,
  }) : variant = ClayButtonVariant.neutral;

  const ClayButton.danger({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.leading,
    this.size = ClayButtonSize.regular,
    this.expand = false,
    this.busy = false,
    this.busyLabel,
    this.ripple = false,
    this.textColor,
  }) : variant = ClayButtonVariant.danger;

  /// Flat text button with subtle hover tint and gentle press squash.
  static Widget text({
    Key? key,
    required String label,
    VoidCallback? onPressed,
    IconData? icon,
    bool danger = false,
    bool expand = false,
    ClayButtonSize size = ClayButtonSize.regular,
    Color? color,
  }) {
    return ClayTextButton(
      key: key,
      label: label,
      onPressed: onPressed,
      icon: icon,
      danger: danger,
      expand: expand,
      size: size,
      color: color,
    );
  }

  final String label;
  final IconData? icon;
  final Widget? leading;
  final VoidCallback? onPressed;
  final ClayButtonVariant variant;
  final ClayButtonSize size;
  final bool expand;
  final bool busy;
  final String? busyLabel;
  final bool ripple;
  final Color? textColor;

  double get _height => switch (size) {
        ClayButtonSize.compact => 36,
        ClayButtonSize.regular => 44,
        ClayButtonSize.large => 54,
      };

  double get _fontSize => switch (size) {
        ClayButtonSize.compact => AppDimensions.fontSm,
        ClayButtonSize.regular => AppDimensions.fontMd,
        ClayButtonSize.large => 16,
      };

  EdgeInsets get _padding => switch (size) {
        ClayButtonSize.compact => const EdgeInsets.symmetric(horizontal: 14),
        ClayButtonSize.regular => const EdgeInsets.symmetric(horizontal: 20),
        ClayButtonSize.large => const EdgeInsets.symmetric(horizontal: 26),
      };

  ClayDecoration _decoration({required bool muted}) {
    final r = _height / 2;
    if (muted) {
      final base = switch (variant) {
        ClayButtonVariant.primary => AppColors.primary,
        ClayButtonVariant.gold => AppColors.gold,
        ClayButtonVariant.danger => AppColors.coral,
        ClayButtonVariant.neutral => AppColors.clay,
      };
      return ClayDecoration(
        color: Color.lerp(base, AppColors.clayDeep, 0.58)!,
        radius: r,
        depth: 4,
        lift: 6,
        shadowOpacity: 0,
        highlightOpacity: 0.35,
        shadeOpacity: 0.22,
      );
    }
    return switch (variant) {
      ClayButtonVariant.primary => ClayDecoration.primary(radius: r, lift: 14),
      ClayButtonVariant.gold => ClayDecoration.gold(radius: r, lift: 14),
      ClayButtonVariant.danger => ClayDecoration.danger(radius: r, lift: 14),
      ClayButtonVariant.neutral => ClayDecoration(
          radius: r,
          depth: 5,
          lift: 14,
        ),
    };
  }

  Color _foreground({required bool muted}) {
    if (muted) {
      return switch (variant) {
        ClayButtonVariant.primary ||
        ClayButtonVariant.danger =>
          Color.lerp(Colors.white, AppColors.sand, 0.18)!,
        ClayButtonVariant.gold ||
        ClayButtonVariant.neutral =>
          AppColors.textMuted,
      };
    }
    if (textColor != null) return textColor!;
    return switch (variant) {
      ClayButtonVariant.primary => AppColors.textOnPrimary,
      ClayButtonVariant.gold => AppColors.textPrimary,
      ClayButtonVariant.danger => Colors.white,
      ClayButtonVariant.neutral => AppColors.textPrimary,
    };
  }

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final muted = !enabled && !busy;
    final fg = _foreground(muted: muted);
    final iconSize = size == ClayButtonSize.compact ? 16.0 : 18.0;
    final decoration = _decoration(muted: muted);

    final labelWidget = AnimatedSwitcher(
      duration: const Duration(milliseconds: 120),
      child: Text(
        busy ? (busyLabel ?? label) : label,
        key: ValueKey(busy),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: fg,
          fontSize: _fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
          height: 1.1,
        ),
      ),
    );

    final row = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy) ...[
          SizedBox(
            width: iconSize,
            height: iconSize,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: fg),
          ),
          const SizedBox(width: 10),
        ] else if (leading != null) ...[
          leading!,
          const SizedBox(width: 10),
        ] else if (icon != null) ...[
          Icon(icon, size: iconSize, color: fg),
          const SizedBox(width: 8),
        ],
        Flexible(child: labelWidget),
      ],
    );

    final surface = Container(
      height: _height,
      padding: _padding,
      decoration: decoration,
      child: row,
    );

    return RepaintBoundary(
      child: Semantics(
        button: true,
        enabled: enabled,
        label: busy ? (busyLabel ?? label) : label,
        onTap: enabled ? onPressed : null,
        excludeSemantics: true,
        child: ClayPressable(
          onTap: enabled ? onPressed : null,
          enabled: enabled,
          child: surface,
          builder: (context, hover, press, child) {
            final scale =
                1 + 0.018 * hover.clamp(0, 1) - 0.035 * press.clamp(0, 1);
            return Transform.scale(scale: scale, child: child);
          },
        ),
      ),
    );
  }
}

/// Flat text button without a raised surface.
class ClayTextButton extends StatelessWidget {
  const ClayTextButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.danger = false,
    this.expand = false,
    this.size = ClayButtonSize.regular,
    this.color,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool danger;
  final bool expand;
  final ClayButtonSize size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final base = !enabled
        ? (danger
            ? Color.lerp(AppColors.coralDeep, AppColors.sand, 0.45)!
            : AppColors.textMuted)
        : (color ?? (danger ? AppColors.coralDeep : AppColors.textSecondary));
    final fontSize = size == ClayButtonSize.compact
        ? AppDimensions.fontSm
        : AppDimensions.fontMd;
    final height = size == ClayButtonSize.compact ? 32.0 : 40.0;

    return RepaintBoundary(
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        onTap: enabled ? onPressed : null,
        excludeSemantics: true,
        child: ClayPressable(
          onTap: onPressed,
          enabled: enabled,
          builder: (context, hover, press, _) {
            final hovered = enabled && hover > 0.5;
            final fg = hovered
                ? (danger ? AppColors.coral : AppColors.primary)
                : base;
            final bg = hovered
                ? (danger ? AppColors.coral : AppColors.mint)
                    .withValues(alpha: 0.35)
                : Colors.transparent;
            return Transform.scale(
              scale: 1 - 0.03 * press.clamp(0, 1),
              child: Container(
                height: height,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(height / 2),
                  color: bg,
                ),
                child: Row(
                  mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 16, color: fg),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: fg,
                          fontSize: fontSize,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
