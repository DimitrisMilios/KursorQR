import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kursorqr/models/qr_design_config.dart';
import 'package:kursorqr/services/file_download_service.dart';
import 'package:kursorqr/services/local_image_picker_service.dart';
import 'package:kursorqr/services/qr_render_service.dart';
import 'package:kursorqr/viewmodels/qr_studio_viewmodel.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

class _ControllableQrRenderService extends QrRenderService {
  Completer<Uint8List?>? badgeCompleter;
  int buildDecorationCalls = 0;
  bool? lastForPreview;
  int exportCalls = 0;

  @override
  Future<Uint8List?> renderBuiltInIconBadge(QrDesignConfig design) {
    final completer = badgeCompleter;
    if (completer != null) return completer.future;
    return Future.value(null);
  }

  @override
  PrettyQrDecoration buildDecoration({
    required QrDesignConfig design,
    Uint8List? centerImageBytes,
    bool forPreview = false,
  }) {
    buildDecorationCalls += 1;
    lastForPreview = forPreview;
    return super.buildDecoration(
      design: design,
      centerImageBytes: centerImageBytes,
      forPreview: forPreview,
    );
  }

  @override
  Future<Uint8List> exportPngBytes({
    required String data,
    required QrDesignConfig design,
    required int sizePx,
    Uint8List? customLogoBytes,
  }) async {
    exportCalls += 1;
    return Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]);
  }
}

class _RecordingFileDownloadService extends FileDownloadService {
  final List<String> fileNames = [];

  @override
  void downloadBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) {
    fileNames.add(fileName);
  }
}

class _StubLocalImagePickerService extends LocalImagePickerService {
  PickedLocalImage? nextImage;

  @override
  Future<PickedLocalImage?> pickLocalLogoImage({required int maxBytes}) async =>
      nextImage;
}

void main() {
  group('QrRenderService.buildDecoration', () {
    final sampleBytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);

    test('wraps center image in ResizeImage(width: 256) when forPreview is true',
        () {
      final service = QrRenderService();
      final decoration = service.buildDecoration(
        design: const QrDesignConfig(),
        centerImageBytes: sampleBytes,
        forPreview: true,
      );

      final image = decoration.image?.image;
      expect(image, isA<ResizeImage>());
      final resized = image! as ResizeImage;
      expect(resized.width, 256);
      expect(resized.allowUpscaling, isFalse);
      expect(resized.imageProvider, isA<MemoryImage>());
      expect((resized.imageProvider as MemoryImage).bytes, same(sampleBytes));
    });

    test('uses unresized MemoryImage by default for full-quality export', () {
      final service = QrRenderService();
      final decoration = service.buildDecoration(
        design: const QrDesignConfig(),
        centerImageBytes: sampleBytes,
      );

      final image = decoration.image?.image;
      expect(image, isA<MemoryImage>());
      expect((image! as MemoryImage).bytes, same(sampleBytes));
    });
  });

  group('QrStudioViewModel', () {
    test(
        'memoizes currentDecoration across unrelated updates and passes forPreview: true',
        () async {
      final render = _ControllableQrRenderService();
      final picker = _StubLocalImagePickerService();
      final downloader = _RecordingFileDownloadService();
      final vm = QrStudioViewModel(
        renderService: render,
        fileDownloadService: downloader,
        localImagePickerService: picker,
        data: 'https://kursorqr.web.app/r/demo',
      );
      addTearDown(vm.dispose);

      final initial = vm.currentDecoration;
      expect(render.buildDecorationCalls, 1);
      expect(render.lastForPreview, isTrue);

      vm.setExportSize(2048);
      vm.updateData('https://kursorqr.web.app/r/updated');
      expect(identical(vm.currentDecoration, initial), isTrue);
      expect(render.buildDecorationCalls, 1);

      await vm.downloadPng();
      expect(identical(vm.currentDecoration, initial), isTrue);
      expect(render.buildDecorationCalls, 1);

      await vm.runSaveDesign((_) async {});
      expect(identical(vm.currentDecoration, initial), isTrue);
      expect(render.buildDecorationCalls, 1);

      vm.setStyle(QrModuleStyle.dots);
      final afterStyle = vm.currentDecoration;
      expect(identical(afterStyle, initial), isFalse);
      expect(render.buildDecorationCalls, 2);

      picker.nextImage = PickedLocalImage(
        bytes: Uint8List.fromList([1, 2, 3, 4]),
        fileName: 'logo.png',
      );
      await vm.pickCustomLogo();
      final afterLogo = vm.currentDecoration;
      expect(identical(afterLogo, afterStyle), isFalse);
      expect(afterLogo.image?.image, isA<ResizeImage>());
      expect(render.buildDecorationCalls, 3);
    });

    test('selectSolidColor disables gradient and sets fgColor in one notify',
        () {
      final vm = QrStudioViewModel(
        renderService: _ControllableQrRenderService(),
        data: 'https://kursorqr.web.app',
        initialDesign: const QrDesignConfig(
          useGradient: true,
          fgColor: Color(0xFF5C1F02),
          fgColorEnd: Color(0xFFC45722),
        ),
      );
      addTearDown(vm.dispose);

      var notifications = 0;
      vm.addListener(() => notifications += 1);

      const target = Color(0xFF8B3103);
      vm.selectSolidColor(target);

      expect(notifications, 1);
      expect(vm.design.useGradient, isFalse);
      expect(vm.design.fgColor.toARGB32(), target.toARGB32());

      vm.selectSolidColor(target);
      expect(notifications, 1);
    });

    test('previewData falls back cleanly while downloadPng enforces non-empty URL',
        () async {
      final downloader = _RecordingFileDownloadService();
      final vm = QrStudioViewModel(
        renderService: _ControllableQrRenderService(),
        fileDownloadService: downloader,
        data: '   ',
        defaultFallbackData: 'https://kursorqr.web.app',
      );
      addTearDown(vm.dispose);

      expect(vm.previewData, 'https://kursorqr.web.app');

      final fileName = await vm.downloadPng();
      expect(fileName, isNull);
      expect(downloader.fileNames, isEmpty);
      expect(vm.statusError, 'Enter a destination URL first.');

      vm.updateData('https://example.com/ok');
      expect(vm.previewData, 'https://example.com/ok');
      expect(await vm.downloadPng(), 'kursorqr-instant-1024px.png');
    });

    test('toHex and parseHex round-trip 6-digit hex colors', () {
      const color = Color(0xFF8B3103);
      expect(QrStudioViewModel.toHex(color), '#8B3103');
      expect(QrStudioViewModel.parseHex('#8b3103'), color);
      expect(QrStudioViewModel.parseHex(' 8B3103 '), color);
      expect(QrStudioViewModel.parseHex('#123'), isNull);
      expect(QrStudioViewModel.parseHex('not-a-hex'), isNull);
    });

    test('runSaveDesign returns true on success and reports QR Style error on failure',
        () async {
      final vm = QrStudioViewModel(
        renderService: _ControllableQrRenderService(),
        data: 'https://kursorqr.web.app/r/demo',
      );
      addTearDown(vm.dispose);

      QrDesignConfig? saved;
      final ok = await vm.runSaveDesign((d) async => saved = d);
      expect(ok, isTrue);
      expect(saved, vm.design);
      expect(vm.isSavingDesign, isFalse);
      expect(vm.statusError, isNull);

      final failed = await vm.runSaveDesign(
        (_) async => throw StateError('network'),
      );
      expect(failed, isFalse);
      expect(vm.isSavingDesign, isFalse);
      expect(vm.statusError, contains('QR Style'));
    });

    test('ignores async Center Icon badge completion after dispose', () async {
      final completer = Completer<Uint8List?>();
      final render = _ControllableQrRenderService()
        ..badgeCompleter = completer;

      final vm = QrStudioViewModel(
        renderService: render,
        data: 'https://kursorqr.web.app/r/demo',
        initialDesign: const QrDesignConfig(iconId: 'web'),
      );

      vm.dispose();
      completer.complete(Uint8List.fromList([1, 2, 3]));
      await Future<void>.delayed(Duration.zero);
      // Reaching here without throwing FlutterError confirms safe disposal.
    });

    test(
        'discards in-flight Center Icon badge completion after clearCenterImage',
        () async {
      final completer = Completer<Uint8List?>();
      final render = _ControllableQrRenderService()
        ..badgeCompleter = completer;

      final vm = QrStudioViewModel(
        renderService: render,
        data: 'https://kursorqr.web.app/r/demo',
        initialDesign: const QrDesignConfig(iconId: 'web'),
      );
      addTearDown(vm.dispose);

      var notifications = 0;
      vm.addListener(() => notifications += 1);

      vm.clearCenterImage();
      expect(notifications, 1);
      expect(vm.design.iconId, isEmpty);
      expect(vm.currentDecoration.image, isNull);

      completer.complete(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 7]));
      await Future<void>.delayed(Duration.zero);

      expect(notifications, 1);
      expect(vm.currentDecoration.image, isNull);
    });
  });
}
