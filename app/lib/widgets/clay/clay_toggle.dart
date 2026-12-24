import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/motion/clay_motion.dart';
import 'clay_decoration.dart';

/// Sunken pill track with a raised clay knob driven by a fast bounded
/// ease-out slide (<= 130 ms) and zero disabled `Opacity` saveLayers.
class ClayToggle extends StatefulWidget {
  const ClayToggle({
    super.key,
    required this.value,
    this.onChanged,
    this.label,
    this.subtitle,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? label;
  final String? subtitle;

  @override
  State<ClayToggle> createState() => _ClayToggleState();
}

class _ClayToggleState extends State<ClayToggle>
    with SingleTickerProviderStateMixin {
  static const double _w = 52;
  static const double _h = 30;
  static const double _knob = 22;
  static const double _pad = 4;
  static const double _travel = _w - _pad * 2 - _knob;
  static const Duration _duration = Duration(milliseconds: 130);

  static const ClayDecoration _enabledKnob = ClayDecoration(
    color: AppColors.clay,
    radius: _knob / 2,
    depth: 3,
    lift: 4,
    shadowOpacity: 0.22,
  );
  static const ClayDecoration _disabledKnob = ClayDecoration(
    color: AppColors.sand,
    radius: _knob / 2,
    depth: 2,
    lift: 2,
    shadowOpacity: 0,
    highlightOpacity: 0.4,
    shadeOpacity: 0.14,
  );

  late final AnimationController _pos;

  @override
  void initState() {
    super.initState();
    _pos = AnimationController(
      vsync: this,
      duration: _duration,
      value: widget.value ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(ClayToggle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      final target = widget.value ? 1.0 : 0.0;
      if (ClayMotion.of(context).enabled) {
        _pos.animateTo(target, curve: Curves.easeOut);
      } else {
        _pos.value = target;
      }
    }
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onChanged != null;
    final trackColor = enabled
        ? (widget.value ? AppColors.primary : AppColors.clayDeep)
        : (widget.value
            ? Color.lerp(AppColors.primary, AppColors.sand, 0.55)!
            : Color.lerp(AppColors.clayDeep, AppColors.sand, 0.35)!);

    final trackDecoration = ClayDecoration.well(
      color: trackColor,
      radius: _h / 2,
      depth: 4,
      shadeOpacity: widget.value ? 0.32 : 0.14,
      highlightOpacity: widget.value ? 0.35 : 0.75,
    );

    final knob = SizedBox(
      width: _knob,
      height: _knob,
      child: DecoratedBox(
        decoration: enabled ? _enabledKnob : _disabledKnob,
      ),
    );

    final switchTrack = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => widget.onChanged!(!widget.value) : null,
        child: Container(
          width: _w,
          height: _h,
          padding: const EdgeInsets.all(_pad),
          alignment: Alignment.centerLeft,
          decoration: trackDecoration,
          child: AnimatedBuilder(
            animation: _pos,
            child: knob,
            builder: (context, child) {
              return Transform.translate(
                offset: Offset(_pos.value * _travel, 0),
                child: child,
              );
            },
          ),
        ),
      ),
    );

    if (widget.label == null) {
      return RepaintBoundary(child: switchTrack);
    }

    return RepaintBoundary(
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? () => widget.onChanged!(!widget.value) : null,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.label!,
                      style: TextStyle(
                        color: enabled
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                        fontSize: AppDimensions.fontMd,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (widget.subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          widget.subtitle!,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: AppDimensions.fontSm,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              IgnorePointer(child: switchTrack),
            ],
          ),
        ),
      ),
    );
  }
}
