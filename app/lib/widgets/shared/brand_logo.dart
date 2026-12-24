import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../clay/clay_decoration.dart';
import 'clay_asset_icon.dart';

/// KursorQR 3D clay emblem seated inside a floating clay tile.
class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    this.size = 42,
    this.radius = AppDimensions.radiusMd,
  });

  static const String logoAsset = 'assets/clay/kursorqr_logo_3d.png';

  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.08),
      alignment: Alignment.center,
      decoration: ClayDecoration(
        color: AppColors.primary,
        radius: radius,
        depth: 4,
        lift: 8,
        shadowOpacity: 0.24,
        highlightColor: AppColors.primaryLight,
        highlightOpacity: 0.5,
        shadeColor: AppColors.primaryDeep,
        shadeOpacity: 0.55,
      ),
      child: ClayAssetIcon(
        asset: logoAsset,
        fallbackIcon: Icons.qr_code_2_rounded,
        fallbackColor: AppColors.gold,
        size: size * 0.84,
        semanticLabel: 'KursorQR logo',
      ),
    );
  }
}
