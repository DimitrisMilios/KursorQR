import 'package:flutter/material.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../models/qr_design_config.dart';
import '../../models/qr_link.dart';
import '../../services/file_download_service.dart';
import '../../services/local_image_picker_service.dart';
import '../../services/qr_render_service.dart';
import '../../viewmodels/qr_studio_viewmodel.dart';
import '../../widgets/clay/clay.dart';
import '../../widgets/shared/clay_asset_icon.dart';
import '../qr_studio/qr_center_icon_picker.dart';
import '../qr_studio/qr_color_knob_row.dart';
import '../qr_studio/qr_module_style_selector.dart';
import '../qr_studio/qr_preview_stage.dart';

T _readOrDefault<T>(BuildContext context, T fallback) {
  try {
    return Provider.of<T>(context, listen: false);
  } on ProviderNotFoundException {
    return fallback;
  }
}

/// Claymorphism QR Studio dialog featuring solid & linear gradients,
/// 16 built-in vector Center Icons, local browser-only PNG/JPG Local Logo
/// selection, QR Style persistence, and 512/1024/2048 px PNG download.
class QrStudioDialog extends StatelessWidget {
  const QrStudioDialog({
    super.key,
    required this.link,
    required this.renderService,
    required this.onSaveDesign,
  });

  final QrLink link;
  final QrRenderService renderService;
  final Future<void> Function(QrDesignConfig design) onSaveDesign;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<QrStudioViewModel>(
      create: (ctx) => QrStudioViewModel(
        renderService: renderService,
        data: link.redirectUrl,
        initialDesign: link.design,
        slugForFilename: link.slug,
        fileDownloadService: _readOrDefault<FileDownloadService>(
          ctx,
          const FileDownloadService(),
        ),
        localImagePickerService: _readOrDefault<LocalImagePickerService>(
          ctx,
          const LocalImagePickerService(),
        ),
      ),
      child: _QrStudioDialogBody(
        link: link,
        onSaveDesign: onSaveDesign,
      ),
    );
  }
}

class _QrStudioDialogBody extends StatefulWidget {
  const _QrStudioDialogBody({
    required this.link,
    required this.onSaveDesign,
  });

  final QrLink link;
  final Future<void> Function(QrDesignConfig design) onSaveDesign;

  @override
  State<_QrStudioDialogBody> createState() => _QrStudioDialogBodyState();
}

class _QrStudioDialogBodyState extends State<_QrStudioDialogBody> {
  late final TextEditingController _fgHexController;
  late final TextEditingController _fgEndHexController;
  late final TextEditingController _bgHexController;

  @override
  void initState() {
    super.initState();
    final design = context.read<QrStudioViewModel>().design;
    _fgHexController =
        TextEditingController(text: QrStudioViewModel.toHex(design.fgColor));
    _fgEndHexController =
        TextEditingController(text: QrStudioViewModel.toHex(design.fgColorEnd));
    _bgHexController =
        TextEditingController(text: QrStudioViewModel.toHex(design.bgColor));
  }

  @override
  void dispose() {
    _fgHexController.dispose();
    _fgEndHexController.dispose();
    _bgHexController.dispose();
    super.dispose();
  }

  void _syncHexControllers(QrDesignConfig design) {
    _fgHexController.text = QrStudioViewModel.toHex(design.fgColor);
    _fgEndHexController.text = QrStudioViewModel.toHex(design.fgColorEnd);
    _bgHexController.text = QrStudioViewModel.toHex(design.bgColor);
  }

  Future<void> _handleDownload() async {
    final vm = context.read<QrStudioViewModel>();
    final fileName = await vm.downloadPng();
    if (fileName != null && mounted) {
      ClayToast.show(context, 'Downloaded $fileName');
    } else if (vm.statusError != null && mounted) {
      ClayToast.show(context, vm.statusError!, error: true);
    }
  }

  Future<void> _handleSaveDesign() async {
    final vm = context.read<QrStudioViewModel>();
    final saved = await vm.runSaveDesign(widget.onSaveDesign);
    if (saved && mounted) {
      ClayToast.show(context, 'QR Style saved.');
    } else if (vm.statusError != null && mounted) {
      ClayToast.show(context, vm.statusError!, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClayDialog(
      width: 880,
      title: 'QR Studio · ${widget.link.title}',
      subtitle: widget.link.redirectUrl,
      subtitleMonospace: true,
      headerIcon: const ClayAssetIcon(
        asset: 'assets/clay/icon_studio.png',
        fallbackIcon: Icons.qr_code_2_rounded,
        size: 32,
      ),
      actions: [
        ClayButton.text(
          label: 'Close',
          onPressed: () => Navigator.of(context).pop(),
        ),
        Selector<QrStudioViewModel, bool>(
          selector: (_, vm) => vm.isSavingDesign,
          builder: (context, isSaving, _) => ClayButton.neutral(
            label: 'Save QR Style',
            busyLabel: 'Saving...',
            icon: Icons.save_outlined,
            busy: isSaving,
            onPressed: isSaving ? null : _handleSaveDesign,
          ),
        ),
        Selector<QrStudioViewModel, ({bool isExporting, int exportSize})>(
          selector: (_, vm) => (
            isExporting: vm.isExporting,
            exportSize: vm.exportSize,
          ),
          builder: (context, slice, _) => ClayButton.primary(
            label: 'Download PNG (${slice.exportSize} px)',
            busyLabel: 'Rendering...',
            icon: Icons.download_rounded,
            busy: slice.isExporting,
            onPressed: slice.isExporting ? null : _handleDownload,
          ),
        ),
      ],
      child: LayoutBuilder(
        builder: (context, constraints) {
          final previewColumn = RepaintBoundary(
            child: SizedBox(
              width: 292,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const QrPreviewStage(size: 260, wellPadding: 16),
                  const _CenterLogoNotice(),
                  const _LowContrastNotice(),
                  const _StatusErrorNotice(),
                ],
              ),
            ),
          );

          final controlsColumn = RepaintBoundary(
            child: _QrStudioControlsColumn(
              fgHexController: _fgHexController,
              fgEndHexController: _fgEndHexController,
              bgHexController: _bgHexController,
              onPresetApplied: _syncHexControllers,
            ),
          );

          if (constraints.maxWidth < 700) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(child: previewColumn),
                const SizedBox(height: 24),
                controlsColumn,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              previewColumn,
              const SizedBox(width: 30),
              Expanded(child: controlsColumn),
            ],
          );
        },
      ),
    );
  }
}

class _CenterLogoNotice extends StatelessWidget {
  const _CenterLogoNotice();

  @override
  Widget build(BuildContext context) {
    return Selector<QrStudioViewModel,
        ({bool hasAnyCenterLogo, bool hasCustomLogo, String? customLogoName})>(
      selector: (_, vm) => (
        hasAnyCenterLogo: vm.hasAnyCenterLogo,
        hasCustomLogo: vm.hasCustomLogo,
        customLogoName: vm.customLogoName,
      ),
      builder: (context, slice, _) {
        if (!slice.hasAnyCenterLogo) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: ClayWell.mint(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.verified_rounded,
                  size: 16,
                  color: AppColors.primaryDeep,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    slice.hasCustomLogo
                        ? 'Local Logo (${slice.customLogoName}) stays 100% local in your browser. Error correction locked to H (30%).'
                        : 'Center Icon enabled — error correction auto-boosted to H (30%) for reliable scanning.',
                    style: const TextStyle(
                      color: AppColors.primaryDeep,
                      fontSize: AppDimensions.fontSm,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LowContrastNotice extends StatelessWidget {
  const _LowContrastNotice();

  @override
  Widget build(BuildContext context) {
    return Selector<QrStudioViewModel, bool>(
      selector: (_, vm) => vm.design.hasLowContrast,
      builder: (context, hasLowContrast, _) {
        if (!hasLowContrast) return const SizedBox.shrink();
        return const Padding(
          padding: EdgeInsets.only(top: 10),
          child: ClayWell.butter(
            padding: EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: AppColors.goldDeep,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Low contrast between foreground and background may reduce camera scan speed.',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: AppDimensions.fontSm,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatusErrorNotice extends StatelessWidget {
  const _StatusErrorNotice();

  @override
  Widget build(BuildContext context) {
    return Selector<QrStudioViewModel, String?>(
      selector: (_, vm) => vm.statusError,
      builder: (context, error, _) {
        if (error == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 10),
          child: ClayWell.coral(
            padding: const EdgeInsets.all(12),
            child: Text(
              error,
              style: const TextStyle(
                color: AppColors.coralDeep,
                fontSize: AppDimensions.fontSm,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _QrStudioControlsColumn extends StatelessWidget {
  const _QrStudioControlsColumn({
    required this.fgHexController,
    required this.fgEndHexController,
    required this.bgHexController,
    required this.onPresetApplied,
  });

  final TextEditingController fgHexController;
  final TextEditingController fgEndHexController;
  final TextEditingController bgHexController;
  final ValueChanged<QrDesignConfig> onPresetApplied;

  @override
  Widget build(BuildContext context) {
    final vm = context.read<QrStudioViewModel>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const ClayLabel(
          'Foreground Fill',
          padding: EdgeInsets.only(left: 4, bottom: 8),
        ),
        Selector<QrStudioViewModel, bool>(
          selector: (_, m) => m.design.useGradient,
          builder: (context, useGradient, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              ClaySegmented<bool>(
                expand: true,
                selected: useGradient,
                puckColor: AppColors.gold,
                selectedForeground: AppColors.textPrimary,
                onChanged: vm.setUseGradient,
                segments: const [
                  ClaySegment(
                    value: false,
                    icon: Icons.format_color_fill_rounded,
                    label: 'Solid',
                  ),
                  ClaySegment(
                    value: true,
                    icon: Icons.gradient_rounded,
                    label: 'Linear gradient',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (useGradient) ...[
                Selector<QrStudioViewModel, ({int fgArgb, int fgEndArgb})>(
                  selector: (_, m) => (
                    fgArgb: m.design.fgColor.toARGB32(),
                    fgEndArgb: m.design.fgColorEnd.toARGB32(),
                  ),
                  builder: (context, _, __) {
                    final design = vm.design;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final preset in QrStudioViewModel.gradientPresets)
                          ClayTile(
                            selected: preset.matches(design),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            onTap: () {
                              vm.applyGradientPreset(preset);
                              onPresetApplied(vm.design);
                            },
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 16,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      colors: [preset.start, preset.end],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  preset.label,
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
                ),
                const SizedBox(height: 14),
                const ClayLabel(
                  'Gradient Start',
                  padding: EdgeInsets.only(left: 4, bottom: 8),
                ),
                Selector<QrStudioViewModel, Color>(
                  selector: (_, m) => m.design.fgColor,
                  builder: (_, fgColor, __) => QrColorKnobRow(
                    swatches: QrStudioViewModel.fgSwatches,
                    selected: fgColor,
                    hexController: fgHexController,
                    onSelect: (c) {
                      vm.setFgColor(c);
                      fgHexController.text = QrStudioViewModel.toHex(c);
                    },
                    onHexChanged: (t) {
                      final parsed = QrStudioViewModel.parseHex(t);
                      if (parsed != null) vm.setFgColor(parsed);
                    },
                  ),
                ),
                const SizedBox(height: 14),
                const ClayLabel(
                  'Gradient End',
                  padding: EdgeInsets.only(left: 4, bottom: 8),
                ),
                Selector<QrStudioViewModel, Color>(
                  selector: (_, m) => m.design.fgColorEnd,
                  builder: (_, fgColorEnd, __) => QrColorKnobRow(
                    swatches: QrStudioViewModel.fgSwatches,
                    selected: fgColorEnd,
                    hexController: fgEndHexController,
                    onSelect: (c) {
                      vm.setFgColorEnd(c);
                      fgEndHexController.text = QrStudioViewModel.toHex(c);
                    },
                    onHexChanged: (t) {
                      final parsed = QrStudioViewModel.parseHex(t);
                      if (parsed != null) vm.setFgColorEnd(parsed);
                    },
                  ),
                ),
                const SizedBox(height: 14),
                Selector<QrStudioViewModel, QrGradientDirection>(
                  selector: (_, m) => m.design.gradientDirection,
                  builder: (_, dir, __) => ClayDropdown<QrGradientDirection>(
                    label: 'Gradient Direction',
                    value: dir,
                    onChanged: vm.setGradientDirection,
                    items: [
                      for (final d in QrGradientDirection.values)
                        ClayDropdownItem(value: d, label: d.label),
                    ],
                  ),
                ),
              ] else
                Selector<QrStudioViewModel, Color>(
                  selector: (_, m) => m.design.fgColor,
                  builder: (_, fgColor, __) => QrColorKnobRow(
                    swatches: QrStudioViewModel.fgSwatches,
                    selected: fgColor,
                    hexController: fgHexController,
                    onSelect: (c) {
                      vm.setFgColor(c);
                      fgHexController.text = QrStudioViewModel.toHex(c);
                    },
                    onHexChanged: (t) {
                      final parsed = QrStudioViewModel.parseHex(t);
                      if (parsed != null) vm.setFgColor(parsed);
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const ClayLabel(
          'Background Color',
          padding: EdgeInsets.only(left: 4, bottom: 8),
        ),
        Selector<QrStudioViewModel, Color>(
          selector: (_, m) => m.design.bgColor,
          builder: (_, bgColor, __) => QrColorKnobRow(
            swatches: QrStudioViewModel.bgSwatches,
            selected: bgColor,
            hexController: bgHexController,
            onSelect: (c) {
              vm.setBgColor(c);
              bgHexController.text = QrStudioViewModel.toHex(c);
            },
            onHexChanged: (t) {
              final parsed = QrStudioViewModel.parseHex(t);
              if (parsed != null) vm.setBgColor(parsed);
            },
          ),
        ),
        const SizedBox(height: 18),
        const ClayLabel(
          'Module Style',
          padding: EdgeInsets.only(left: 4, bottom: 8),
        ),
        const QrModuleStyleSelector(),
        const SizedBox(height: 18),
        Row(
          children: [
            const Expanded(
              child: ClayLabel(
                'Center Icon or Local Logo',
                padding: EdgeInsets.only(left: 4),
              ),
            ),
            ClayButton.neutral(
              label: 'Add Local Logo',
              icon: Icons.upload_file_rounded,
              size: ClayButtonSize.compact,
              onPressed: vm.pickCustomLogo,
            ),
            Selector<QrStudioViewModel, bool>(
              selector: (_, m) => m.hasAnyCenterLogo,
              builder: (_, hasAny, __) {
                if (!hasAny) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ClayButton.text(
                    label: 'Clear',
                    size: ClayButtonSize.compact,
                    danger: true,
                    onPressed: vm.clearCenterImage,
                  ),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        const QrCenterIconPicker(),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Selector<QrStudioViewModel,
                  ({int effectiveErrorLevel, bool hasAnyCenterLogo})>(
                selector: (_, m) => (
                  effectiveErrorLevel: m.effectiveErrorLevel,
                  hasAnyCenterLogo: m.hasAnyCenterLogo,
                ),
                builder: (_, slice, __) => ClayDropdown<int>(
                  label: 'Error Correction',
                  value: slice.effectiveErrorLevel,
                  onChanged: slice.hasAnyCenterLogo ? null : vm.setErrorLevel,
                  items: const [
                    ClayDropdownItem(
                      value: QrErrorCorrectLevel.M,
                      label: 'M (15%)',
                    ),
                    ClayDropdownItem(
                      value: QrErrorCorrectLevel.Q,
                      label: 'Q (25%)',
                    ),
                    ClayDropdownItem(
                      value: QrErrorCorrectLevel.H,
                      label: 'H (30% · Best)',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Selector<QrStudioViewModel, int>(
                selector: (_, m) => m.exportSize,
                builder: (_, exportSize, __) => ClayDropdown<int>(
                  label: 'PNG Resolution',
                  value: exportSize,
                  onChanged: vm.setExportSize,
                  items: const [
                    ClayDropdownItem(value: 512, label: '512 × 512 px'),
                    ClayDropdownItem(value: 1024, label: '1024 × 1024 px'),
                    ClayDropdownItem(value: 2048, label: '2048 × 2048 px'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
