import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import '../core/app_config.dart';
import '../models/qr_design_config.dart';
import '../services/file_download_service.dart';
import '../services/local_image_picker_service.dart';
import '../services/qr_render_service.dart';

/// Curated linear gradient presets for one-click QR Style selection.
@immutable
class QrGradientPreset {
  const QrGradientPreset({
    required this.label,
    required this.start,
    required this.end,
  });

  final String label;
  final Color start;
  final Color end;

  bool matches(QrDesignConfig design) =>
      design.useGradient &&
      design.fgColor.toARGB32() == start.toARGB32() &&
      design.fgColorEnd.toARGB32() == end.toARGB32();
}

/// MVVM ViewModel for QR Studio (used both in Instant QR Studio and inside
/// the per-link QR Studio dialog).
class QrStudioViewModel extends ChangeNotifier {
  QrStudioViewModel({
    required QrRenderService renderService,
    required String data,
    QrDesignConfig initialDesign = const QrDesignConfig(),
    this.slugForFilename = 'instant',
    this.defaultFallbackData = '',
    FileDownloadService fileDownloadService = const FileDownloadService(),
    LocalImagePickerService localImagePickerService =
        const LocalImagePickerService(),
  })  : _renderService = renderService,
        _fileDownloadService = fileDownloadService,
        _localImagePickerService = localImagePickerService,
        _data = data,
        _design = initialDesign {
    _refreshIconBadge();
  }

  static const List<Color> fgSwatches = [
    Color(0xFF8B3103),
    Color(0xFF5C1F02),
    Color(0xFF2C1608),
    Color(0xFF4F46E5),
    Color(0xFF1D4ED8),
    Color(0xFF1A4731),
    Color(0xFF7C3AED),
  ];

  static const List<Color> bgSwatches = [
    Color(0xFFFFFFFF),
    Color(0xFFF7F1E3),
    Color(0xFFEAE0C8),
    Color(0xFFF9EAC8),
    Color(0xFFECFDF5),
    Color(0xFF2C1608),
  ];

  static const List<QrGradientPreset> gradientPresets = [
    QrGradientPreset(
      label: 'Deep Rust → Terracotta',
      start: Color(0xFF5C1F02),
      end: Color(0xFFC45722),
    ),
    QrGradientPreset(
      label: 'Deep Rust → Gold',
      start: Color(0xFF8B3103),
      end: Color(0xFFDFA94B),
    ),
    QrGradientPreset(
      label: 'Indigo → Ocean',
      start: Color(0xFF4F46E5),
      end: Color(0xFF0284C7),
    ),
    QrGradientPreset(
      label: 'Forest → Emerald',
      start: Color(0xFF1A4731),
      end: Color(0xFF52B788),
    ),
  ];

  final QrRenderService _renderService;
  final FileDownloadService _fileDownloadService;
  final LocalImagePickerService _localImagePickerService;
  final String slugForFilename;
  final String defaultFallbackData;

  String _data;
  QrDesignConfig _design;
  int _exportSize = 1024;
  Uint8List? _renderedIconBytes;
  Uint8List? _customLogoBytes;
  String? _customLogoName;
  bool _isExporting = false;
  bool _isSavingDesign = false;
  String? _statusError;
  int _iconRenderEpoch = 0;
  bool _disposed = false;

  PrettyQrDecoration? _cachedDecoration;
  QrDesignConfig? _cachedDecorationDesign;
  Uint8List? _cachedDecorationBytes;

  String get data => _data;
  String get previewData {
    final trimmed = _data.trim();
    return trimmed.isEmpty ? defaultFallbackData : trimmed;
  }

  QrDesignConfig get design => _design;
  int get exportSize => _exportSize;
  Uint8List? get customLogoBytes => _customLogoBytes;
  String? get customLogoName => _customLogoName;
  bool get hasCustomLogo => _customLogoBytes != null;
  bool get hasAnyCenterLogo => hasCustomLogo || _design.iconId.isNotEmpty;
  bool get isExporting => _isExporting;
  bool get isSavingDesign => _isSavingDesign;
  String? get statusError => _statusError;

  int get effectiveErrorLevel =>
      hasAnyCenterLogo ? QrErrorCorrectLevel.H : _design.errorLevel;

  PrettyQrDecoration get currentDecoration {
    final centerBytes = _customLogoBytes ?? _renderedIconBytes;
    final cached = _cachedDecoration;
    if (cached != null &&
        _cachedDecorationDesign == _design &&
        identical(_cachedDecorationBytes, centerBytes)) {
      return cached;
    }
    final next = _renderService.buildDecoration(
      design: _design,
      centerImageBytes: centerBytes,
      forPreview: true,
    );
    _cachedDecoration = next;
    _cachedDecorationDesign = _design;
    _cachedDecorationBytes = centerBytes;
    return next;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotifyListeners() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void updateData(String nextData) {
    if (_data == nextData) return;
    _data = nextData;
    _safeNotifyListeners();
  }

  void setUseGradient(bool enabled) {
    if (_design.useGradient == enabled) return;
    _design = _design.copyWith(useGradient: enabled);
    _safeNotifyListeners();
    _refreshIconBadge();
  }

  void applyGradientPreset(QrGradientPreset preset) {
    _design = _design.copyWith(
      useGradient: true,
      fgColor: preset.start,
      fgColorEnd: preset.end,
    );
    _safeNotifyListeners();
    _refreshIconBadge();
  }

  /// Atomically switches to solid foreground fill with [color] in one update.
  void selectSolidColor(Color color) {
    if (!_design.useGradient && _design.fgColor.toARGB32() == color.toARGB32()) {
      return;
    }
    _design = _design.copyWith(
      useGradient: false,
      fgColor: color,
    );
    _safeNotifyListeners();
    _refreshIconBadge();
  }

  void setFgColor(Color color) {
    if (_design.fgColor.toARGB32() == color.toARGB32()) return;
    _design = _design.copyWith(fgColor: color);
    _safeNotifyListeners();
    _refreshIconBadge();
  }

  void setFgColorEnd(Color color) {
    if (_design.fgColorEnd.toARGB32() == color.toARGB32()) return;
    _design = _design.copyWith(fgColorEnd: color);
    _safeNotifyListeners();
    _refreshIconBadge();
  }

  void setGradientDirection(QrGradientDirection direction) {
    if (_design.gradientDirection == direction) return;
    _design = _design.copyWith(gradientDirection: direction);
    _safeNotifyListeners();
    _refreshIconBadge();
  }

  void setBgColor(Color color) {
    if (_design.bgColor.toARGB32() == color.toARGB32()) return;
    _design = _design.copyWith(bgColor: color);
    _safeNotifyListeners();
    _refreshIconBadge();
  }

  void setStyle(QrModuleStyle style) {
    if (_design.style == style) return;
    _design = _design.copyWith(style: style);
    _safeNotifyListeners();
  }

  void setErrorLevel(int level) {
    if (_design.errorLevel == level) return;
    _design = _design.copyWith(errorLevel: level);
    _safeNotifyListeners();
  }

  void setExportSize(int sizePx) {
    if (_exportSize == sizePx) return;
    _exportSize = sizePx;
    _safeNotifyListeners();
  }

  /// Selects a built-in Center Icon (or empty string to clear). Clears Local Logo.
  void selectBuiltInIcon(String iconId) {
    _customLogoBytes = null;
    _customLogoName = null;
    _statusError = null;
    _design = _design.copyWith(
      iconId: iconId,
      errorLevel: iconId.isNotEmpty ? QrErrorCorrectLevel.H : _design.errorLevel,
    );
    _safeNotifyListeners();
    _refreshIconBadge();
  }

  void clearCenterImage() {
    _iconRenderEpoch++;
    _customLogoBytes = null;
    _customLogoName = null;
    _renderedIconBytes = null;
    _statusError = null;
    _design = _design.copyWith(iconId: '');
    _safeNotifyListeners();
  }

  /// Picks a Local Logo PNG/JPG/WebP strictly in browser memory (never uploaded).
  Future<void> pickCustomLogo() async {
    _statusError = null;
    _safeNotifyListeners();
    try {
      final picked = await _localImagePickerService.pickLocalLogoImage(
        maxBytes: AppConfig.maxLocalLogoBytes,
      );
      if (picked == null || _disposed) return;
      _customLogoBytes = picked.bytes;
      _customLogoName = picked.fileName;
      _design = _design.copyWith(
        iconId: '',
        errorLevel: QrErrorCorrectLevel.H,
      );
      _safeNotifyListeners();
    } catch (e) {
      _statusError = e.toString();
      _safeNotifyListeners();
    }
  }

  Future<String?> downloadPng() async {
    final targetData = _data.trim();
    if (targetData.isEmpty) {
      _statusError = 'Enter a destination URL first.';
      _safeNotifyListeners();
      return null;
    }

    _isExporting = true;
    _statusError = null;
    _safeNotifyListeners();

    try {
      final bytes = await _renderService.exportPngBytes(
        data: targetData,
        design: _design,
        sizePx: _exportSize,
        customLogoBytes: _customLogoBytes,
      );
      final fileName = 'kursorqr-$slugForFilename-${_exportSize}px.png';
      _fileDownloadService.downloadBytes(
        bytes: bytes,
        fileName: fileName,
        mimeType: 'image/png',
      );
      return fileName;
    } catch (e) {
      _statusError = 'PNG export failed: $e';
      return null;
    } finally {
      _isExporting = false;
      _safeNotifyListeners();
    }
  }

  Future<bool> runSaveDesign(Future<void> Function(QrDesignConfig) onSave) async {
    _isSavingDesign = true;
    _statusError = null;
    _safeNotifyListeners();
    try {
      await onSave(_design);
      return true;
    } catch (e) {
      _statusError = 'Failed to save QR Style: $e';
      return false;
    } finally {
      _isSavingDesign = false;
      _safeNotifyListeners();
    }
  }

  Future<void> _refreshIconBadge() async {
    if (_design.iconId.isEmpty) {
      if (_renderedIconBytes != null) {
        _renderedIconBytes = null;
        _safeNotifyListeners();
      }
      return;
    }

    final epoch = ++_iconRenderEpoch;
    try {
      final bytes = await _renderService.renderBuiltInIconBadge(_design);
      if (!_disposed && epoch == _iconRenderEpoch) {
        _renderedIconBytes = bytes;
        _safeNotifyListeners();
      }
    } catch (_) {
      // Ignore off-screen test environment rendering errors gracefully.
    }
  }

  static String toHex(Color color) {
    final argb = color.toARGB32();
    return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  static Color? parseHex(String raw) {
    final cleaned = raw.trim().replaceFirst('#', '');
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(cleaned)) return null;
    return Color(int.parse('FF$cleaned', radix: 16));
  }
}
