import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/qr_design_config.dart';
import '../../viewmodels/qr_studio_viewmodel.dart';
import '../../widgets/clay/clay.dart';

/// Shared module style segmented control used by both QR Studio and Instant QR Studio.
class QrModuleStyleSelector extends StatelessWidget {
  const QrModuleStyleSelector({super.key});

  static final List<ClaySegment<QrModuleStyle>> _segments = [
    for (final s in QrModuleStyle.values)
      ClaySegment(value: s, label: s.label),
  ];

  @override
  Widget build(BuildContext context) {
    return Selector<QrStudioViewModel, QrModuleStyle>(
      selector: (_, vm) => vm.design.style,
      builder: (context, selectedStyle, _) {
        return ClaySegmented<QrModuleStyle>(
          expand: true,
          selected: selectedStyle,
          puckColor: AppColors.gold,
          selectedForeground: AppColors.textPrimary,
          onChanged: context.read<QrStudioViewModel>().setStyle,
          segments: _segments,
        );
      },
    );
  }
}
