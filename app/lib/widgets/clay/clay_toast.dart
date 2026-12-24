import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/motion/clay_motion.dart';
import 'clay_decoration.dart';

/// Floating clay toast with a fast compositor slide/fade transition,
/// replacing every Material [SnackBar].
class ClayToast {
  const ClayToast._();

  static OverlayEntry? _current;

  static void show(
    BuildContext context,
    String message, {
    bool error = false,
    IconData? icon,
    Duration duration = ClayDurations.toast,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final motion = ClayMotion.of(context);
    dismiss();
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => _ToastWidget(
        message: message,
        error: error,
        icon: icon,
        duration: duration,
        motion: motion,
        onDone: () {
          if (_current == entry) _current = null;
          if (entry.mounted) entry.remove();
        },
      ),
    );
    _current = entry;
    overlay.insert(entry);
  }

  static void dismiss() {
    final e = _current;
    _current = null;
    if (e != null && e.mounted) e.remove();
  }
}

class _ToastWidget extends StatefulWidget {
  const _ToastWidget({
    required this.message,
    required this.error,
    required this.icon,
    required this.duration,
    required this.motion,
    required this.onDone,
  });

  final String message;
  final bool error;
  final IconData? icon;
  final Duration duration;
  final ClayMotion motion;
  final VoidCallback onDone;

  @override
  State<_ToastWidget> createState() => _ToastWidgetState();
}

class _ToastWidgetState extends State<_ToastWidget>
    with SingleTickerProviderStateMixin {
  static const Duration _transitionDuration = Duration(milliseconds: 130);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _transitionDuration,
  );
  late final Animation<double> _fade = _controller.drive(
    CurveTween(curve: Curves.easeOut),
  );
  late final Animation<Offset> _slide = _controller.drive(
    Tween<Offset>(begin: const Offset(0, 0.35), end: Offset.zero)
        .chain(CurveTween(curve: Curves.easeOutCubic)),
  );

  Timer? _dismissTimer;
  bool _closing = false;
  double _dragDy = 0;

  bool get _motionEnabled => widget.motion.enabled;

  @override
  void initState() {
    super.initState();
    if (_motionEnabled) {
      _controller.forward();
    } else {
      _controller.value = 1.0;
    }
    _dismissTimer = Timer(widget.duration, _close);
  }

  void _close() {
    if (_closing || !mounted) return;
    _dismissTimer?.cancel();
    _closing = true;
    if (!_motionEnabled) {
      widget.onDone();
      return;
    }
    _controller.reverse().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final iconData = widget.icon ??
        (widget.error ? Icons.close_rounded : Icons.check_rounded);
    final tileColor = widget.error ? AppColors.coral : AppColors.sage;
    final asset = widget.error
        ? 'assets/clay/toast_error.png'
        : 'assets/clay/toast_check.png';
    final bottom = MediaQuery.paddingOf(context).bottom + 24;

    final card = GestureDetector(
      onTap: _close,
      onVerticalDragUpdate: (d) {
        if (d.delta.dy > 0 || _dragDy > 0) {
          setState(
            () => _dragDy = (_dragDy + d.delta.dy).clamp(0, 200),
          );
        }
      },
      onVerticalDragEnd: (d) {
        if (_dragDy > 24 || (d.primaryVelocity ?? 0) > 300) {
          _close();
        } else {
          setState(() => _dragDy = 0);
        }
      },
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.fromLTRB(10, 10, 20, 10),
          decoration: const ClayDecoration(
            color: AppColors.clay,
            radius: AppDimensions.radiusClay,
            depth: 5,
            lift: 14,
            shadowOpacity: 0.24,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: ClayDecoration(
                  color: tileColor,
                  radius: 12,
                  depth: 3,
                  lift: 4,
                  shadowOpacity: 0.2,
                  highlightOpacity: 0.6,
                  shadeOpacity: 0.3,
                  shadeColor: widget.error
                      ? AppColors.coralDeep
                      : AppColors.primaryDeep,
                ),
                child: widget.icon != null
                    ? Icon(iconData, size: 20, color: Colors.white)
                    : Image.asset(
                        asset,
                        width: 24,
                        height: 24,
                        cacheWidth: 48,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (_, __, ___) => Icon(
                          iconData,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Flexible(
                child: Text(
                  widget.message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: AppDimensions.fontMd,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final isolated = RepaintBoundary(
      child: _dragDy == 0
          ? card
          : Transform.translate(offset: Offset(0, _dragDy), child: card),
    );

    final animated = _motionEnabled
        ? SlideTransition(
            position: _slide,
            child: FadeTransition(opacity: _fade, child: isolated),
          )
        : isolated;

    return Positioned(
      left: 16,
      right: 16,
      bottom: bottom,
      child: IgnorePointer(
        ignoring: _closing,
        child: Center(child: animated),
      ),
    );
  }
}
