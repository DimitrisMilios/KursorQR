import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../models/qr_link.dart';
import '../../viewmodels/dashboard_viewmodel.dart';
import '../../viewmodels/qr_link_form_viewmodel.dart';
import '../../widgets/clay/clay.dart';
import '../../widgets/shared/brand_icons.dart';
import '../../widgets/shared/clay_asset_icon.dart';

/// Claymorphism modal form to create or edit a QR Link, strictly bound to
/// [QrLinkFormViewModel] with narrow [Selector] rebuild scoping.
class QrLinkFormDialog extends StatefulWidget {
  const QrLinkFormDialog({
    super.key,
    this.existing,
  });

  final QrLink? existing;

  @override
  State<QrLinkFormDialog> createState() => _QrLinkFormDialogState();
}

class _QrLinkFormDialogState extends State<QrLinkFormDialog> {
  late final QrLinkFormViewModel _vm;
  late final TextEditingController _slugController;
  late final TextEditingController _titleController;
  late final TextEditingController _webUrlController;
  late final TextEditingController _iosUrlController;
  late final TextEditingController _androidUrlController;

  @override
  void initState() {
    super.initState();
    _vm = QrLinkFormViewModel(
      dashboardViewModel: context.read<DashboardViewModel>(),
      existing: widget.existing,
    );
    _slugController = TextEditingController(text: _vm.slug);
    _titleController = TextEditingController(text: _vm.title);
    _webUrlController = TextEditingController(text: _vm.webUrl);
    _iosUrlController = TextEditingController(text: _vm.iosUrl);
    _androidUrlController = TextEditingController(text: _vm.androidUrl);
  }

  @override
  void dispose() {
    _vm.dispose();
    _slugController.dispose();
    _titleController.dispose();
    _webUrlController.dispose();
    _iosUrlController.dispose();
    _androidUrlController.dispose();
    super.dispose();
  }

  void _shuffleSlug() {
    final next = _vm.regenerateSlug();
    _slugController.text = next;
  }

  Future<void> _save() async {
    final savedSlug = await _vm.submit();
    if (savedSlug != null && mounted) {
      Navigator.of(context).pop(savedSlug);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;

    return ChangeNotifierProvider<QrLinkFormViewModel>.value(
      value: _vm,
      child: ClayDialog(
        width: 540,
        title: isEditing ? 'Edit QR Link' : 'New QR Link',
        subtitle: isEditing
            ? 'Update Destinations anytime without reprinting.'
            : 'Set a permanent Slug and optional app store Destinations.',
        headerIcon: const ClayAssetIcon(
          asset: 'assets/clay/icon_link.png',
          fallbackIcon: Icons.link_rounded,
          size: 32,
        ),
        actions: [
          Selector<QrLinkFormViewModel, bool>(
            selector: (_, vm) => vm.isSaving,
            builder: (context, isSaving, _) => ClayButton.text(
              label: 'Cancel',
              onPressed: isSaving ? null : () => Navigator.of(context).pop(),
            ),
          ),
          Selector<QrLinkFormViewModel, bool>(
            selector: (_, vm) => vm.isSaving,
            builder: (context, isSaving, _) => ClayButton.primary(
              label: isEditing ? 'Save changes' : 'Create QR Link',
              busyLabel: 'Saving...',
              busy: isSaving,
              onPressed: isSaving ? null : _save,
            ),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Selector<QrLinkFormViewModel, String?>(
              selector: (_, vm) => vm.submitError,
              builder: (context, submitError, _) {
                if (submitError == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: ClayWell.coral(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      submitError,
                      style: const TextStyle(
                        color: AppColors.coralDeep,
                        fontSize: AppDimensions.fontBody,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                );
              },
            ),
            Selector<QrLinkFormViewModel, String?>(
              selector: (_, vm) => vm.slugError,
              builder: (context, slugError, _) => ClayField(
                controller: _slugController,
                enabled: !isEditing,
                label: 'Slug',
                hint: 'my-app',
                prefixText: 'kursorqr.web.app/r/',
                monospace: true,
                errorText: slugError,
                helperText: isEditing
                    ? 'Slug is permanent so printed QR codes never break.'
                    : 'Lowercase a-z, 0-9, "-" or "_" (3-48 chars).',
                onChanged: _vm.setSlug,
                suffix: isEditing
                    ? null
                    : ClayIconButton(
                        icon: Icons.shuffle_rounded,
                        tooltip: 'Generate random Slug',
                        flat: true,
                        size: 32,
                        iconSize: 18,
                        onPressed: _shuffleSlug,
                      ),
              ),
            ),
            const SizedBox(height: 16),
            Selector<QrLinkFormViewModel, String?>(
              selector: (_, vm) => vm.titleError,
              builder: (context, titleError, _) => ClayField(
                controller: _titleController,
                label: 'QR Link name',
                hint: 'App Store launch poster',
                maxLength: 120,
                errorText: titleError,
                onChanged: _vm.setTitle,
              ),
            ),
            const SizedBox(height: 16),
            Selector<QrLinkFormViewModel, String?>(
              selector: (_, vm) => vm.webUrlError,
              builder: (context, webUrlError, _) => ClayField(
                controller: _webUrlController,
                label: 'Web fallback Destination (required)',
                hint: 'https://yourdomain.com/download',
                keyboardType: TextInputType.url,
                errorText: webUrlError,
                onChanged: _vm.setWebUrl,
                prefix: const Icon(
                  Icons.language_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Selector<QrLinkFormViewModel, String?>(
              selector: (_, vm) => vm.iosUrlError,
              builder: (context, iosUrlError, _) => ClayField(
                controller: _iosUrlController,
                label: 'iOS App Store Destination (optional)',
                hint: 'https://apps.apple.com/app/id000000000',
                keyboardType: TextInputType.url,
                errorText: iosUrlError,
                onChanged: _vm.setIosUrl,
                prefix: const Center(
                  widthFactor: 1,
                  child: BrandVectorIcon(
                    BrandIconKind.apple,
                    size: 17,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Selector<QrLinkFormViewModel, String?>(
              selector: (_, vm) => vm.androidUrlError,
              builder: (context, androidUrlError, _) => ClayField(
                controller: _androidUrlController,
                label: 'Google Play Destination (optional)',
                hint: 'https://play.google.com/store/apps/details?id=com.example.app',
                keyboardType: TextInputType.url,
                errorText: androidUrlError,
                onChanged: _vm.setAndroidUrl,
                prefix: const Center(
                  widthFactor: 1,
                  child: BrandVectorIcon(
                    BrandIconKind.googlePlay,
                    size: 16,
                    color: AppColors.textMuted,
                    multicolor: true,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            ClayWell(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Selector<QrLinkFormViewModel, bool>(
                selector: (_, vm) => vm.isActive,
                builder: (context, isActive, _) => ClayToggle(
                  value: isActive,
                  label: 'Active',
                  subtitle:
                      'Turn off to set Link Status to Paused without deleting the QR Link.',
                  onChanged: _vm.setActive,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
