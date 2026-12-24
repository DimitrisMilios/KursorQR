import 'package:flutter/material.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_dimensions.dart';
import '../../viewmodels/qr_studio_viewmodel.dart';
import '../../widgets/clay/clay.dart';

typedef _QrPreviewSlice = ({
  String data,
  int errorLevel,
  PrettyQrDecoration decoration,
  Color bgColor,
});

/// Shared tactile preview well used by both QR Studio and Instant QR Studio.
/// Rebuilds only when the preview data, error level, background color, or
/// memoized [PrettyQrDecoration] changes.
class QrPreviewStage extends StatelessWidget {
  const QrPreviewStage({
    super.key,
    this.size = 260,
    this.wellPadding = 16,
  });

  final double size;
  final double wellPadding;

  @override
  Widget build(BuildContext context) {
    return Selector<QrStudioViewModel, _QrPreviewSlice>(
      selector: (_, vm) => (
        data: vm.previewData,
        errorLevel: vm.effectiveErrorLevel,
        decoration: vm.currentDecoration,
        bgColor: vm.design.bgColor,
      ),
      builder: (context, slice, _) {
        return ClayWell(
          padding: EdgeInsets.all(wellPadding),
          radius: AppDimensions.radiusClayLg,
          child: RepaintBoundary(
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: slice.bgColor,
                borderRadius: BorderRadius.circular(20),
              ),
              clipBehavior: Clip.antiAlias,
              child: PrettyQrView.data(
                data: slice.data,
                errorCorrectLevel: slice.errorLevel,
                decoration: slice.decoration,
              ),
            ),
          ),
        );
      },
    );
  }
}
