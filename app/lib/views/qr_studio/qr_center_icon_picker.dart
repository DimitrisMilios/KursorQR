import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/qr_icon_catalog.dart';
import '../../viewmodels/qr_studio_viewmodel.dart';
import '../../widgets/clay/clay.dart';
import '../../widgets/shared/brand_icons.dart';

typedef _CenterIconSlice = ({
  bool hasAnyCenterLogo,
  bool hasCustomLogo,
  String iconId,
});

/// Shared Center Icon picker grid used by both QR Studio and Instant QR Studio.
/// Pass [maxIcons] to show a compact subset (e.g. `4` on Instant QR Studio).
class QrCenterIconPicker extends StatelessWidget {
  const QrCenterIconPicker({
    super.key,
    this.maxIcons,
    this.tilePadding = const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    this.glyphSpacing = 5,
  });

  final int? maxIcons;
  final EdgeInsetsGeometry tilePadding;
  final double glyphSpacing;

  @override
  Widget build(BuildContext context) {
    final icons = maxIcons == null
        ? QrIconCatalog.all
        : QrIconCatalog.all.take(maxIcons!).toList(growable: false);

    return Selector<QrStudioViewModel, _CenterIconSlice>(
      selector: (_, vm) => (
        hasAnyCenterLogo: vm.hasAnyCenterLogo,
        hasCustomLogo: vm.hasCustomLogo,
        iconId: vm.design.iconId,
      ),
      builder: (context, slice, _) {
        final vm = context.read<QrStudioViewModel>();
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ClayTile(
              selected: !slice.hasAnyCenterLogo,
              onTap: vm.clearCenterImage,
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 7,
              ),
              child: const Text(
                'None',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: AppDimensions.fontSm,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final item in icons)
              ClayTile(
                selected: !slice.hasCustomLogo && slice.iconId == item.id,
                onTap: () => vm.selectBuiltInIcon(item.id),
                padding: tilePadding,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    item.buildGlyph(
                      size: 16,
                      color: AppColors.textPrimary,
                      multicolorBrand: true,
                    ),
                    SizedBox(width: glyphSpacing),
                    Text(
                      item.label,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: AppDimensions.fontSm,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
