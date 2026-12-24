import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kursorqr/core/qr_icon_catalog.dart';
import 'package:kursorqr/models/qr_design_config.dart';
import 'package:kursorqr/models/qr_link.dart';
import 'package:kursorqr/services/file_download_service.dart';
import 'package:kursorqr/services/local_image_picker_service.dart';
import 'package:kursorqr/services/qr_render_service.dart';
import 'package:kursorqr/viewmodels/qr_studio_viewmodel.dart';
import 'package:kursorqr/views/dialogs/qr_studio_dialog.dart';
import 'package:kursorqr/views/landing/instant_qr_sandbox.dart';
import 'package:kursorqr/views/qr_studio/qr_center_icon_picker.dart';
import 'package:kursorqr/views/qr_studio/qr_color_knob_row.dart';
import 'package:kursorqr/views/qr_studio/qr_module_style_selector.dart';
import 'package:kursorqr/views/qr_studio/qr_preview_stage.dart';
import 'package:kursorqr/widgets/clay/clay.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:provider/provider.dart';

class _TestQrRenderService extends QrRenderService {
  Completer<Uint8List?>? badgeCompleter;
  Completer<Uint8List>? exportCompleter;
  int buildDecorationCalls = 0;
  PrettyQrDecoration? lastBuiltDecoration;

  @override
  Future<Uint8List?> renderBuiltInIconBadge(QrDesignConfig design) {
    final c = badgeCompleter;
    if (c != null) return c.future;
    return Future.value(null);
  }

  @override
  PrettyQrDecoration buildDecoration({
    required QrDesignConfig design,
    Uint8List? centerImageBytes,
    bool forPreview = false,
  }) {
    buildDecorationCalls += 1;
    final decoration = super.buildDecoration(
      design: design,
      centerImageBytes: centerImageBytes,
      forPreview: forPreview,
    );
    lastBuiltDecoration = decoration;
    return decoration;
  }

  @override
  Future<Uint8List> exportPngBytes({
    required String data,
    required QrDesignConfig design,
    required int sizePx,
    Uint8List? customLogoBytes,
  }) {
    final c = exportCompleter;
    if (c != null) return c.future;
    return Future.value(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]));
  }
}

class _FakeDownloadService extends FileDownloadService {
  final List<String> files = [];

  @override
  void downloadBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) {
    files.add(fileName);
  }
}

class _FakePickerService extends LocalImagePickerService {
  PickedLocalImage? nextImage;

  @override
  Future<PickedLocalImage?> pickLocalLogoImage({required int maxBytes}) async =>
      nextImage;
}

QrLink _sampleLink({QrDesignConfig design = const QrDesignConfig()}) => QrLink(
      slug: 'promo',
      ownerId: 'uid-1',
      title: 'Spring Launch',
      webUrl: 'https://example.com',
      iosUrl: '',
      androidUrl: '',
      isActive: true,
      totalScans: 0,
      iosScans: 0,
      androidScans: 0,
      design: design,
    );

Future<Set<Type>> _captureRebuiltTypes(
  WidgetTester tester,
  Future<void> Function() action,
) async {
  final rebuilt = <Type>{};
  final previous = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = (Element element, bool builtOnce) {
    rebuilt.add(element.widget.runtimeType);
    previous?.call(element, builtOnce);
  };
  try {
    await action();
    await tester.pump();
  } finally {
    debugOnRebuildDirtyWidget = previous;
  }
  return rebuilt;
}

void main() {
  group('QrStudioDialog', () {
    testWidgets(
        'renders canonical GLOSSARY.md copy and reuses shared QR Studio components',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final render = _TestQrRenderService();
      final picker = _FakePickerService()
        ..nextImage = PickedLocalImage(
          bytes: Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]),
          fileName: 'brand.png',
        );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<QrRenderService>.value(value: render),
            Provider<FileDownloadService>.value(value: _FakeDownloadService()),
            Provider<LocalImagePickerService>.value(value: picker),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: QrStudioDialog(
                  link: _sampleLink(
                    design: const QrDesignConfig(iconId: 'web'),
                  ),
                  onSaveDesign: (_) async {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('QR Studio · Spring Launch'), findsOneWidget);
      expect(find.text('Save QR Style'), findsOneWidget);
      expect(find.text('Add Local Logo'), findsOneWidget);
      expect(find.text('CENTER ICON OR LOCAL LOGO'), findsOneWidget);
      expect(find.textContaining('Center Icon enabled'), findsOneWidget);
      expect(find.byType(QrPreviewStage), findsOneWidget);
      expect(find.byType(QrColorKnobRow), findsWidgets);
      expect(find.byType(QrCenterIconPicker), findsOneWidget);
      expect(find.byType(QrModuleStyleSelector), findsOneWidget);
      // 1 None tile + all 16 catalog icons
      expect(
        find.descendant(
          of: find.byType(QrCenterIconPicker),
          matching: find.byType(ClayTile),
        ),
        findsNWidgets(1 + QrIconCatalog.all.length),
      );

      // Adding a Local Logo updates the privacy notice with canonical copy.
      await tester.tap(find.text('Add Local Logo'));
      await tester.pump();
      expect(find.textContaining('Local Logo (brand.png)'), findsOneWidget);
    });

    testWidgets(
        'isolates async Center Icon badge completion to preview stage only',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final badgeCompleter = Completer<Uint8List?>();
      final render = _TestQrRenderService()..badgeCompleter = badgeCompleter;

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<QrRenderService>.value(value: render),
            Provider<FileDownloadService>.value(value: _FakeDownloadService()),
            Provider<LocalImagePickerService>.value(
              value: _FakePickerService(),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: QrStudioDialog(
                  link: _sampleLink(
                    design: const QrDesignConfig(iconId: 'web'),
                  ),
                  onSaveDesign: (_) async {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final qrBefore = tester.widget<PrettyQrView>(find.byType(PrettyQrView));
      expect(render.lastBuiltDecoration?.image, isNull);
      final callsBefore = render.buildDecorationCalls;

      final rebuilt = await _captureRebuiltTypes(tester, () async {
        badgeCompleter.complete(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 9]));
        await tester.pump();
      });

      final qrAfter = tester.widget<PrettyQrView>(find.byType(PrettyQrView));
      expect(render.buildDecorationCalls, callsBefore + 1);
      expect(identical(qrAfter, qrBefore), isFalse);
      expect(render.lastBuiltDecoration?.image?.image, isA<ResizeImage>());
      expect(rebuilt, isNotEmpty);
      expect(rebuilt.contains(ClayDialog), isFalse);
      expect(rebuilt.contains(QrCenterIconPicker), isFalse);
      expect(rebuilt.contains(QrModuleStyleSelector), isFalse);
      expect(rebuilt.contains(QrColorKnobRow), isFalse);
      expect(rebuilt.contains(ClayButton), isFalse);
    });

    testWidgets(
        'changing PNG resolution or export busy state does not rebuild preview or unrelated controls',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final exportCompleter = Completer<Uint8List>();
      final render = _TestQrRenderService()..exportCompleter = exportCompleter;
      final downloader = _FakeDownloadService();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<QrRenderService>.value(value: render),
            Provider<FileDownloadService>.value(value: downloader),
            Provider<LocalImagePickerService>.value(
              value: _FakePickerService(),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: QrStudioDialog(
                  link: _sampleLink(),
                  onSaveDesign: (_) async {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final callsBefore = render.buildDecorationCalls;
      final qrBefore = tester.widget<PrettyQrView>(find.byType(PrettyQrView));

      // Change PNG Resolution from 1024 to 2048 px.
      await tester.tap(find.text('1024 × 1024 px'));
      await tester.pumpAndSettle();
      final rebuiltOnSize = await _captureRebuiltTypes(tester, () async {
        await tester.tap(find.text('2048 × 2048 px').last);
        await tester.pumpAndSettle();
      });

      final qrAfterSize = tester.widget<PrettyQrView>(find.byType(PrettyQrView));
      expect(find.text('Download PNG (2048 px)'), findsOneWidget);
      expect(render.buildDecorationCalls, callsBefore);
      expect(identical(qrAfterSize, qrBefore), isTrue);
      expect(rebuiltOnSize, isNotEmpty);
      expect(rebuiltOnSize.contains(ClayDialog), isFalse);
      expect(rebuiltOnSize.contains(QrCenterIconPicker), isFalse);
      expect(rebuiltOnSize.contains(QrModuleStyleSelector), isFalse);
      expect(rebuiltOnSize.contains(QrColorKnobRow), isFalse);

      // Trigger PNG export and verify busy state isolates rebuilds.
      final rebuiltOnExport = await _captureRebuiltTypes(tester, () async {
        await tester.tap(find.text('Download PNG (2048 px)'));
      });
      final qrAfterExport =
          tester.widget<PrettyQrView>(find.byType(PrettyQrView));
      expect(render.buildDecorationCalls, callsBefore);
      expect(identical(qrAfterExport, qrBefore), isTrue);
      expect(rebuiltOnExport, isNotEmpty);
      expect(rebuiltOnExport.contains(QrCenterIconPicker), isFalse);
      expect(rebuiltOnExport.contains(QrModuleStyleSelector), isFalse);
      expect(rebuiltOnExport.contains(QrColorKnobRow), isFalse);

      exportCompleter.complete(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]));
      await tester.pumpAndSettle();
      expect(downloader.files, ['kursorqr-promo-2048px.png']);
    });
  });

  group('InstantQrSandbox', () {
    testWidgets(
        'renders canonical GLOSSARY.md copy with shared components and 4 Center Icons',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final vm = QrStudioViewModel(
        renderService: _TestQrRenderService(),
        data: 'https://kursorqr.web.app',
        defaultFallbackData: 'https://kursorqr.web.app',
        initialDesign: const QrDesignConfig(
          useGradient: true,
          fgColor: Color(0xFF5C1F02),
          fgColorEnd: Color(0xFFC45722),
          iconId: 'app_store',
        ),
      );
      addTearDown(vm.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<QrStudioViewModel>.value(
          value: vm,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: InstantQrSandbox(
                  onMakeDynamic: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Instant QR Studio'), findsOneWidget);
      expect(find.textContaining('QR Style'), findsOneWidget);
      expect(find.text('Try the QR studio'), findsNothing);
      expect(find.byType(QrPreviewStage), findsOneWidget);
      expect(find.byType(QrCenterIconPicker), findsOneWidget);
      expect(find.byType(QrModuleStyleSelector), findsOneWidget);
      // 1 None tile + first 4 catalog icons
      expect(
        find.descendant(
          of: find.byType(QrCenterIconPicker),
          matching: find.byType(ClayTile),
        ),
        findsNWidgets(5),
      );
    });

    testWidgets(
        'debounces URL typing (~150 ms) and fires 1 notify on solid color preset',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final vm = QrStudioViewModel(
        renderService: _TestQrRenderService(),
        data: 'https://kursorqr.web.app',
        defaultFallbackData: 'https://kursorqr.web.app',
        initialDesign: const QrDesignConfig(
          useGradient: true,
          fgColor: Color(0xFF5C1F02),
          fgColorEnd: Color(0xFFC45722),
        ),
      );
      addTearDown(vm.dispose);

      var notifications = 0;
      vm.addListener(() => notifications += 1);

      await tester.pumpWidget(
        ChangeNotifierProvider<QrStudioViewModel>.value(
          value: vm,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: InstantQrSandbox(
                  onMakeDynamic: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Rapid typing should not immediately mutate vm.data or notify.
      await tester.enterText(find.byType(TextField), 'https://example.com/1');
      await tester.pump(const Duration(milliseconds: 60));
      await tester.enterText(find.byType(TextField), 'https://example.com/12');
      await tester.pump(const Duration(milliseconds: 60));
      expect(vm.data, 'https://kursorqr.web.app');
      expect(notifications, 0);

      // After ~150 ms debounce expires, update fires once.
      await tester.pump(const Duration(milliseconds: 120));
      expect(vm.data, 'https://example.com/12');
      expect(notifications, 1);

      // Classic Deep Rust solid knob should fire exactly 1 notification.
      notifications = 0;
      await tester.tap(find.byTooltip('Classic Deep Rust'));
      await tester.pump();
      expect(vm.design.useGradient, isFalse);
      expect(notifications, 1);
    });
  });
}
