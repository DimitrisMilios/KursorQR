import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../viewmodels/qr_studio_viewmodel.dart';
import '../../widgets/clay/clay.dart';
import '../../widgets/shared/clay_asset_icon.dart';
import '../qr_studio/qr_center_icon_picker.dart';
import '../qr_studio/qr_module_style_selector.dart';
import '../qr_studio/qr_preview_stage.dart';

/// Public no-account Instant QR Studio showcase built with tactile clay controls.
class InstantQrSandbox extends StatefulWidget {
  const InstantQrSandbox({
    super.key,
    required this.sandboxVm,
    required this.onMakeDynamic,
  });

  final QrStudioViewModel sandboxVm;
  final VoidCallback onMakeDynamic;

  @override
  State<InstantQrSandbox> createState() => _InstantQrSandboxState();
}

class _InstantQrSandboxState extends State<InstantQrSandbox> {
  static const Duration _urlDebounceDuration = Duration(milliseconds: 150);

  late final TextEditingController _urlController;
  Timer? _urlDebounce;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.sandboxVm.data);
  }

  @override
  void dispose() {
    _urlDebounce?.cancel();
    _urlController.dispose();
    super.dispose();
  }

  void _onUrlChanged(String value) {
    _urlDebounce?.cancel();
    _urlDebounce = Timer(_urlDebounceDuration, () {
      if (mounted) {
        widget.sandboxVm.updateData(value);
      }
    });
  }

  Future<void> _downloadPng() async {
    _urlDebounce?.cancel();
    widget.sandboxVm.updateData(_urlController.text);
    final fileName = await widget.sandboxVm.downloadPng();
    if (fileName != null && mounted) {
      ClayToast.show(context, 'Downloaded $fileName');
    } else if (widget.sandboxVm.statusError != null && mounted) {
      ClayToast.show(context, widget.sandboxVm.statusError!, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<QrStudioViewModel>.value(
      value: widget.sandboxVm,
      child: ClayPanel(
        radius: AppDimensions.radiusClayXl,
        padding: const EdgeInsets.all(30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: const ClayDecoration.well(
                    radius: AppDimensions.radiusClaySm,
                    depth: 4,
                  ),
                  child: const ClayAssetIcon(
                    asset: 'assets/clay/icon_studio.png',
                    fallbackIcon: Icons.auto_awesome_rounded,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Instant QR Studio',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.6,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Customize a QR Style right here and export a crisp PNG — no account required.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: AppDimensions.fontMd,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 26),
            LayoutBuilder(
              builder: (context, constraints) {
                final previewColumn = RepaintBoundary(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const QrPreviewStage(size: 224, wellPadding: 20),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        alignment: WrapAlignment.center,
                        children: [
                          Selector<QrStudioViewModel, bool>(
                            selector: (_, vm) => vm.isExporting,
                            builder: (_, isExporting, __) => ClayButton.primary(
                              label: 'Download PNG',
                              busyLabel: 'Rendering...',
                              icon: Icons.download_rounded,
                              busy: isExporting,
                              onPressed: isExporting ? null : _downloadPng,
                            ),
                          ),
                          ClayButton.gold(
                            label: 'Make dynamic',
                            icon: Icons.dynamic_feed_rounded,
                            onPressed: widget.onMakeDynamic,
                          ),
                        ],
                      ),
                    ],
                  ),
                );

                final controlsColumn = RepaintBoundary(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClayField(
                        controller: _urlController,
                        label: 'Destination URL',
                        hint: 'https://yourdomain.com',
                        keyboardType: TextInputType.url,
                        onChanged: _onUrlChanged,
                        prefix: const Icon(
                          Icons.link_rounded,
                          size: 18,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const ClayLabel(
                        'Palette & Gradient',
                        padding: EdgeInsets.only(left: 4, bottom: 10),
                      ),
                      const _PaletteKnobGroup(),
                      const SizedBox(height: 20),
                      const ClayLabel(
                        'Center Icon',
                        padding: EdgeInsets.only(left: 4, bottom: 10),
                      ),
                      const QrCenterIconPicker(
                        maxIcons: 4,
                        tilePadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        glyphSpacing: 6,
                      ),
                      const SizedBox(height: 20),
                      const ClayLabel(
                        'Module Style',
                        padding: EdgeInsets.only(left: 4, bottom: 10),
                      ),
                      const QrModuleStyleSelector(),
                    ],
                  ),
                );

                if (constraints.maxWidth < 780) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(child: previewColumn),
                      const SizedBox(height: 28),
                      controlsColumn,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    previewColumn,
                    const SizedBox(width: 36),
                    Expanded(child: controlsColumn),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PaletteKnobGroup extends StatelessWidget {
  const _PaletteKnobGroup();

  @override
  Widget build(BuildContext context) {
    return Selector<QrStudioViewModel,
        ({bool useGradient, int fgArgb, int fgEndArgb})>(
      selector: (_, vm) => (
        useGradient: vm.design.useGradient,
        fgArgb: vm.design.fgColor.toARGB32(),
        fgEndArgb: vm.design.fgColorEnd.toARGB32(),
      ),
      builder: (context, slice, _) {
        final vm = context.read<QrStudioViewModel>();
        final design = vm.design;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final preset in QrStudioViewModel.gradientPresets)
              ClayColorKnob(
                color: preset.start,
                gradientEnd: preset.end,
                tooltip: preset.label,
                selected: preset.matches(design),
                onTap: () => vm.applyGradientPreset(preset),
              ),
            ClayColorKnob(
              color: AppColors.primary,
              tooltip: 'Classic Deep Rust',
              selected: !slice.useGradient,
              onTap: () => vm.selectSolidColor(AppColors.primary),
            ),
          ],
        );
      },
    );
  }
}
