import 'package:flutter/material.dart';

import '../../core/icons/brand_icon_painter.dart';
import '../../core/qr_icon_catalog.dart';

export '../../core/icons/brand_icon_painter.dart'
    show BrandIconKind, paintBrandIcon;

/// Widget wrapper rendering a [BrandIconKind] cleanly at [size].
class BrandVectorIcon extends StatelessWidget {
  const BrandVectorIcon(
    this.kind, {
    super.key,
    this.size = 18,
    this.color = Colors.black,
    this.multicolor = false,
  });

  final BrandIconKind kind;
  final double size;
  final Color color;
  final bool multicolor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BrandIconPainter(
          kind: kind,
          color: color,
          multicolor: multicolor,
        ),
      ),
    );
  }
}

class _BrandIconPainter extends CustomPainter {
  const _BrandIconPainter({
    required this.kind,
    required this.color,
    required this.multicolor,
  });

  final BrandIconKind kind;
  final Color color;
  final bool multicolor;

  @override
  void paint(Canvas canvas, Size size) {
    paintBrandIcon(
      canvas,
      Offset.zero & size,
      kind,
      color: color,
      multicolor: multicolor,
    );
  }

  @override
  bool shouldRepaint(_BrandIconPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.color != color ||
      oldDelegate.multicolor != multicolor;
}

/// Widget helper for rendering a [QrCenterIconOption] glyph in UI controls.
/// Kept in `widgets/` so `core/qr_icon_catalog.dart` never imports widgets.
extension QrCenterIconOptionGlyph on QrCenterIconOption {
  Widget buildGlyph({
    double size = 16,
    required Color color,
    bool multicolorBrand = false,
  }) {
    if (brandIcon != null) {
      return BrandVectorIcon(
        brandIcon!,
        size: size,
        color: color,
        multicolor: multicolorBrand,
      );
    }
    return Icon(icon, size: size, color: color);
  }
}
