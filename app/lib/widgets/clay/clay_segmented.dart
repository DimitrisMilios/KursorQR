import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/motion/clay_motion.dart';
import 'clay_decoration.dart';

class ClaySegment<T> {
  const ClaySegment({
    required this.value,
    this.label,
    this.icon,
    this.tooltip,
  }) : assert(label != null || icon != null);

  final T value;
  final String? label;
  final IconData? icon;
  final String? tooltip;
}

/// Sunken pill track with a raised clay puck animated via a single fast
/// bounded ease-out slide (<= 140 ms) and GPU-only translation.
/// Replaces every Material [SegmentedButton].
class ClaySegmented<T> extends StatefulWidget {
  const ClaySegmented({
    super.key,
    required this.segments,
    required this.selected,
    this.onChanged,
    this.height = 42,
    this.expand = false,
    this.puckColor = AppColors.clay,
    this.selectedForeground,
    this.segmentWidth,
  });

  final List<ClaySegment<T>> segments;
  final T selected;
  final ValueChanged<T>? onChanged;
  final double height;
  final bool expand;
  final Color puckColor;
  final Color? selectedForeground;
  final double? segmentWidth;

  @override
  State<ClaySegmented<T>> createState() => _ClaySegmentedState<T>();
}

class _ClaySegmentedState<T> extends State<ClaySegmented<T>>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 130);

  late final AnimationController _pos;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _index = _indexOf(widget.selected);
    _pos = AnimationController(
      vsync: this,
      duration: _duration,
      lowerBound: 0,
      upperBound: (widget.segments.length - 1).clamp(1, 1000).toDouble(),
      value: _index.toDouble(),
    );
  }

  int _indexOf(T value) {
    final i = widget.segments.indexWhere((s) => s.value == value);
    return i < 0 ? 0 : i;
  }

  @override
  void didUpdateWidget(ClaySegmented<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newIndex = _indexOf(widget.selected);
    if (newIndex != _index) _moveTo(newIndex);
  }

  void _moveTo(int newIndex) {
    _index = newIndex;
    final target = newIndex.toDouble();
    if (ClayMotion.of(context).enabled) {
      _pos.animateTo(target, curve: Curves.easeOut);
    } else {
      _pos.value = target;
    }
  }

  void _tap(int i) {
    if (widget.onChanged == null || i == _index) return;
    widget.onChanged!(widget.segments[i].value);
    if (_indexOf(widget.selected) == _index) _moveTo(i);
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.segments.length;
    final enabled = widget.onChanged != null;
    final selectedFg = enabled
        ? (widget.selectedForeground ??
            (widget.puckColor.computeLuminance() < 0.4
                ? AppColors.textOnPrimary
                : AppColors.primaryDeep))
        : AppColors.textMuted;
    const pad = 4.0;
    final puckH = widget.height - pad * 2;
    final isPrimary = widget.puckColor == AppColors.primary;
    final isGold = widget.puckColor == AppColors.gold;
    final puckDeco = ClayDecoration(
      color: enabled
          ? widget.puckColor
          : Color.lerp(widget.puckColor, AppColors.sand, 0.5)!,
      radius: puckH / 2,
      depth: 4,
      lift: 6,
      shadowOpacity: enabled ? 0.18 : 0,
      highlightColor: isPrimary
          ? AppColors.primaryLight
          : isGold
              ? AppColors.goldLight
              : AppColors.clayLight,
      shadeColor: isPrimary
          ? AppColors.primaryDeep
          : isGold
              ? AppColors.goldDeep
              : AppColors.clayShade,
      highlightOpacity: isPrimary ? 0.5 : 0.85,
      shadeOpacity: isPrimary || isGold ? 0.5 : 0.16,
    );

    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segW = widget.segmentWidth ??
              (widget.expand && constraints.hasBoundedWidth
                  ? (constraints.maxWidth - pad * 2) / n
                  : _intrinsicSegmentWidth());
          final trackW = segW * n + pad * 2;
          final puck = RepaintBoundary(
            child: SizedBox(
              width: segW,
              height: puckH,
              child: DecoratedBox(decoration: puckDeco),
            ),
          );

          return Container(
            width: trackW,
            height: widget.height,
            decoration: ClayDecoration.well(radius: widget.height / 2, depth: 4),
            child: Stack(
              children: [
                Positioned(
                  left: pad,
                  top: pad,
                  child: AnimatedBuilder(
                    animation: _pos,
                    child: puck,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(_pos.value * segW, 0),
                      child: child,
                    ),
                  ),
                ),
                Row(
                  children: [
                    const SizedBox(width: pad),
                    for (var i = 0; i < n; i++)
                      _SegmentLabel(
                        width: segW,
                        height: puckH,
                        segment: widget.segments[i],
                        selected: i == _index,
                        selectedColor: selectedFg,
                        onTap: enabled ? () => _tap(i) : null,
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  double _intrinsicSegmentWidth() {
    var maxW = 0.0;
    for (final s in widget.segments) {
      var w = 24.0;
      if (s.icon != null) w += 18;
      if (s.label != null) {
        final tp = TextPainter(
          text: TextSpan(
            text: s.label,
            style: const TextStyle(
              fontSize: AppDimensions.fontBody,
              fontWeight: FontWeight.w800,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        w += tp.width + (s.icon != null ? 6 : 0);
      }
      if (w > maxW) maxW = w;
    }
    return maxW;
  }
}

class _SegmentLabel extends StatelessWidget {
  const _SegmentLabel({
    required this.width,
    required this.height,
    required this.segment,
    required this.selected,
    required this.selectedColor,
    required this.onTap,
  });

  final double width;
  final double height;
  final ClaySegment<dynamic> segment;
  final bool selected;
  final Color selectedColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? selectedColor : AppColors.textMuted;
    Widget child = SizedBox(
      width: width,
      height: height,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (segment.icon != null)
            Icon(segment.icon, size: 16, color: color),
          if (segment.icon != null && segment.label != null)
            const SizedBox(width: 6),
          if (segment.label != null)
            Flexible(
              child: Text(
                segment.label!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: AppDimensions.fontBody,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
    if (segment.tooltip != null) {
      child = Tooltip(message: segment.tooltip!, child: child);
    }
    return MouseRegion(
      cursor: onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: child,
      ),
    );
  }
}
