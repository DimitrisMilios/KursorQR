import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../widgets/clay/clay.dart';

/// Static 3D Blender clay hero render (`assets/clay/hero_qr_scene.webp`)
/// with DPR-aware decoding and [RepaintBoundary] isolation.
class HeroQrRender extends StatelessWidget {
  const HeroQrRender({super.key});

  static const String assetPath = 'assets/clay/hero_qr_scene.webp';
  static const double renderWidth = 720;
  static const double renderHeight = 560;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final decodeWidth = math.min(
      (renderWidth * dpr).round(),
      renderWidth.toInt() * 2,
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: renderWidth),
      child: AspectRatio(
        aspectRatio: renderWidth / renderHeight,
        child: RepaintBoundary(
          child: FittedBox(
            fit: BoxFit.contain,
            child: Image.asset(
              assetPath,
              width: renderWidth,
              height: renderHeight,
              cacheWidth: decodeWidth,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              semanticLabel: '3D clay QR code flanked by iOS and Android phones',
              errorBuilder: (_, __, ___) => const ClayPanel(
                width: renderWidth,
                height: renderHeight,
                radius: AppDimensions.radiusClayXl,
                alignment: Alignment.center,
                child: Icon(
                  Icons.qr_code_2_rounded,
                  size: 120,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
