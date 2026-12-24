import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

/// DPR-aware, cached 3D Blender clay icon with graceful Material icon fallback.
class ClayAssetIcon extends StatelessWidget {
  const ClayAssetIcon({
    super.key,
    required this.asset,
    required this.fallbackIcon,
    this.size = 40,
    this.fallbackColor = AppColors.primary,
    this.semanticLabel,
  });

  final String asset;
  final IconData fallbackIcon;
  final double size;
  final Color fallbackColor;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final decodePx = math.min((size * dpr).round(), (size * 2).round());

    return Image.asset(
      asset,
      width: size,
      height: size,
      cacheWidth: decodePx > 0 ? decodePx : null,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      semanticLabel: semanticLabel,
      errorBuilder: (_, __, ___) => Icon(
        fallbackIcon,
        size: size * 0.62,
        color: fallbackColor,
      ),
    );
  }
}
