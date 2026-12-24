import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../widgets/clay/clay.dart';
import '../../widgets/shared/clay_asset_icon.dart';

/// Floating clay GDPR transparency banner with a fast compositor slide/fade
/// transition (<= 140 ms; instant when reduced motion is enabled).
///
/// Unmounts completely once dismissed so zero hit targets or GPU layers remain.
class GdprFloatingBanner extends StatefulWidget {
  const GdprFloatingBanner({
    super.key,
    required this.visible,
    required this.onOpenPolicy,
    required this.onDismiss,
  });

  final bool visible;
  final VoidCallback onOpenPolicy;
  final VoidCallback onDismiss;

  @override
  State<GdprFloatingBanner> createState() => _GdprFloatingBannerState();
}

class _GdprFloatingBannerState extends State<GdprFloatingBanner>
    with SingleTickerProviderStateMixin {
  static const Duration _transitionDuration = Duration(milliseconds: 130);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _transitionDuration,
    value: widget.visible ? 1.0 : 0.0,
  );
  late final Animation<double> _fade = _controller.drive(
    CurveTween(curve: Curves.easeOut),
  );
  late final Animation<Offset> _slide = _controller.drive(
    Tween<Offset>(begin: const Offset(0, 1.0), end: Offset.zero)
        .chain(CurveTween(curve: Curves.easeOutCubic)),
  );
  bool _removed = false;

  @override
  void initState() {
    super.initState();
    _removed = !widget.visible;
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && !widget.visible && mounted) {
        setState(() => _removed = true);
      }
    });
  }

  @override
  void didUpdateWidget(GdprFloatingBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible == oldWidget.visible) return;
    final motionEnabled = ClayMotion.of(context).enabled;
    if (widget.visible) {
      _removed = false;
      if (motionEnabled) {
        _controller.forward();
      } else {
        _controller.value = 1.0;
      }
    } else {
      if (motionEnabled) {
        _controller.reverse();
      } else {
        _controller.value = 0.0;
        _removed = true;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible && _removed) return const SizedBox.shrink();

    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClayButton.text(
          label: 'Privacy & Cookies',
          size: ClayButtonSize.compact,
          onPressed: widget.onOpenPolicy,
        ),
        const SizedBox(width: 8),
        ClayButton.neutral(
          label: 'Got it',
          size: ClayButtonSize.compact,
          onPressed: widget.onDismiss,
        ),
      ],
    );

    const message = Row(
      children: [
        ClayAssetIcon(
          asset: 'assets/clay/feature_gdpr.png',
          fallbackIcon: Icons.verified_user_rounded,
          size: 30,
        ),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            'Zero tracking cookies · Zero IP logging. QR scans store no personal data; essential session storage is used only when you sign in.',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: AppDimensions.fontBody,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
        ),
      ],
    );

    final banner = RepaintBoundary(
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppDimensions.maxContentWidth,
              ),
              child: ClayPanel(
                radius: AppDimensions.radiusClay,
                lift: 16,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth >= 700) {
                      return Row(
                        children: [
                          const Expanded(child: message),
                          const SizedBox(width: 16),
                          actions,
                        ],
                      );
                    }
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        message,
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: actions,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return IgnorePointer(
      ignoring: !widget.visible,
      child: SlideTransition(
        position: _slide,
        child: FadeTransition(
          opacity: _fade,
          child: banner,
        ),
      ),
    );
  }
}
