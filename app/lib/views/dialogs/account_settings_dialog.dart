import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/dashboard_viewmodel.dart';
import '../../widgets/clay/clay.dart';
import '../../widgets/shared/clay_asset_icon.dart';
import 'confirm_danger_dialog.dart';
import 'gdpr_policy_dialog.dart';

/// Account & Privacy modal (GDPR Art. 20 JSON Export + Art. 17 Erasure).
/// Reads [AuthViewModel] and [DashboardViewModel] from Provider with narrow
/// [Selector]s so unrelated notifications do not rebuild static chrome.
class AccountSettingsDialog extends StatelessWidget {
  const AccountSettingsDialog({super.key});

  Future<void> _confirmAndDeleteAccount(BuildContext context) async {
    final authVm = context.read<AuthViewModel>();
    final navigator = Navigator.of(context);
    final confirmed = await showClayDialog<bool>(
      context: context,
      builder: (_) => const ConfirmDangerDialog(
        title: 'Erase account and all data',
        message:
            'This GDPR Right to Erasure action permanently deletes:\n\n'
            '• All of your QR Links (printed QR codes will stop redirecting)\n'
            '• Your Free Quota record in EU Cloud Firestore\n'
            '• Your Firebase Authentication account\n\n'
            'This cannot be undone.',
        confirmLabel: 'Erase everything',
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final deleted = await authVm.deleteAccountAndAllData();
    if (deleted && context.mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return ClayDialog(
      width: 500,
      title: 'Account & Privacy',
      subtitle: 'Export your data or erase your account anytime.',
      headerIcon: const ClayAssetIcon(
        asset: 'assets/clay/icon_account.png',
        fallbackIcon: Icons.manage_accounts_rounded,
        size: 32,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Account metadata well
          ClayWell(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Selector<DashboardViewModel, String>(
                  selector: (_, vm) => vm.ownerEmail,
                  builder: (context, ownerEmail, _) => Text(
                    ownerEmail,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 18,
                  runSpacing: 6,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.sage,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'Verified account',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: AppDimensions.fontSm,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.qr_code_2_rounded,
                          size: 15,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Selector<DashboardViewModel, ({int used, int max})>(
                          selector: (_, vm) => (
                            used: vm.usedQuota,
                            max: vm.maxQuota,
                          ),
                          builder: (context, quota, _) => Text(
                            'Free Quota ${quota.used} / ${quota.max}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: AppDimensions.fontSm,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Selector<AuthViewModel, String?>(
            selector: (_, vm) => vm.errorMessage,
            builder: (context, errorMessage, _) {
              if (errorMessage == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: ClayWell.coral(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    errorMessage,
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
          const ClayLabel(
            'GDPR Data Rights',
            padding: EdgeInsets.only(left: 4, bottom: 10),
          ),
          Selector<AuthViewModel, bool>(
            selector: (_, vm) => vm.isBusy,
            builder: (context, isBusy, _) => ClayButton.neutral(
              label: 'Export data as JSON (Art. 20)',
              icon: Icons.download_rounded,
              expand: true,
              onPressed: isBusy
                  ? null
                  : () {
                      context.read<DashboardViewModel>().exportMyDataAsJson();
                      ClayToast.show(
                        context,
                        'Exported kursorqr-gdpr-export.json',
                      );
                    },
            ),
          ),
          const SizedBox(height: 10),
          ClayButton.neutral(
            label: 'Privacy & Cookies',
            icon: Icons.shield_outlined,
            expand: true,
            onPressed: () => showClayDialog<void>(
              context: context,
              builder: (_) => const GdprPolicyDialog(),
            ),
          ),
          const SizedBox(height: 22),
          ClayWell.coral(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ClayLabel(
                  'Danger Zone · GDPR Art. 17 Right to Erasure',
                  color: AppColors.coralDeep,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Deletes all your QR Links, Free Quota record, and authentication account permanently.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: AppDimensions.fontSm,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                Selector<AuthViewModel, bool>(
                  selector: (_, vm) => vm.isBusy,
                  builder: (context, isBusy, _) => ClayButton.danger(
                    label: 'Delete account and all data',
                    busyLabel: 'Erasing...',
                    icon: Icons.delete_forever_rounded,
                    expand: true,
                    busy: isBusy,
                    onPressed: isBusy
                        ? null
                        : () => _confirmAndDeleteAccount(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
