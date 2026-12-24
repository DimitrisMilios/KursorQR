import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kursorqr/core/icons/brand_icon_painter.dart';
import 'package:kursorqr/core/qr_icon_catalog.dart';

void main() {
  test('paintBrandIcon paints all BrandIconKind variants without widget deps',
      () async {
    for (final kind in BrandIconKind.values) {
      for (final multicolor in const [false, true]) {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(
          recorder,
          const ui.Rect.fromLTWH(0, 0, 48, 48),
        );
        paintBrandIcon(
          canvas,
          const ui.Rect.fromLTWH(0, 0, 48, 48),
          kind,
          color: const ui.Color(0xFF8B3103),
          multicolor: multicolor,
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(48, 48);
        picture.dispose();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        image.dispose();

        expect(bytes, isNotNull);
        // Ensure at least one pixel has non-zero alpha (something was drawn).
        final data = bytes!.buffer.asUint8List();
        var hasVisiblePixel = false;
        for (var i = 3; i < data.length; i += 4) {
          if (data[i] > 0) {
            hasVisiblePixel = true;
            break;
          }
        }
        expect(hasVisiblePixel, isTrue, reason: '$kind multicolor=$multicolor');
      }
    }
  });

  test('QrIconCatalog maps apple and google play entries to BrandIconKind', () {
    expect(
      QrIconCatalog.findById('app_store')?.brandIcon,
      BrandIconKind.apple,
    );
    expect(
      QrIconCatalog.findById('android')?.brandIcon,
      BrandIconKind.googlePlay,
    );
    expect(QrIconCatalog.findById('web')?.brandIcon, isNull);
  });
}
