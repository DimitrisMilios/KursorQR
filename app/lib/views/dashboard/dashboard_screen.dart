import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../models/qr_link.dart';
import '../../services/qr_render_service.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/dashboard_viewmodel.dart';
import '../../widgets/clay/clay.dart';
import '../../widgets/shared/ambient_background.dart';
import '../dialogs/account_settings_dialog.dart';
import '../dialogs/confirm_danger_dialog.dart';
import '../dialogs/gdpr_policy_dialog.dart';
import '../dialogs/qr_link_form_dialog.dart';
import '../dialogs/qr_studio_dialog.dart';
import 'dashboard_empty_state.dart';
import 'dashboard_navbar.dart';
import 'metric_clay_card.dart';
import 'qr_link_clay_card.dart';
import 'quota_meter_panel.dart';

/// Multi-tenant user dashboard strictly wired to [DashboardViewModel] and
/// [AuthViewModel] with granular [Selector] rebuild scoping.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final TextEditingController _searchController = TextEditingController();

  DashboardViewModel get _vm => context.read<DashboardViewModel>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final vm = _vm;
      if (!vm.hasLoadedOnce) vm.refresh(force: true);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCreateOrEdit({QrLink? existing}) async {
    final dashVm = _vm;
    if (existing == null && dashVm.isQuotaReached) {
      ClayToast.show(
        context,
        'Free Quota reached (${dashVm.maxQuota}/${dashVm.maxQuota}). Delete an unused QR Link first.',
        error: true,
      );
      return;
    }

    final savedSlug = await showClayDialog<String>(
      context: context,
      builder: (_) => ChangeNotifierProvider<DashboardViewModel>.value(
        value: dashVm,
        child: QrLinkFormDialog(existing: existing),
      ),
    );
    if (savedSlug != null && mounted) {
      ClayToast.show(
        context,
        existing == null
            ? 'Created /r/$savedSlug'
            : 'Updated /r/$savedSlug',
      );
    }
  }

  Future<void> _openQrStudio(QrLink link) async {
    final vm = _vm;
    final renderService = context.read<QrRenderService>();
    await showClayDialog<void>(
      context: context,
      builder: (_) => QrStudioDialog(
        link: link,
        renderService: renderService,
        onSaveDesign: (design) => vm.saveLinkDesign(
          slug: link.slug,
          design: design,
        ),
      ),
    );
  }

  Future<void> _openAccountSettings() async {
    final dashVm = _vm;
    await showClayDialog<void>(
      context: context,
      builder: (_) => ChangeNotifierProvider<DashboardViewModel>.value(
        value: dashVm,
        child: const AccountSettingsDialog(),
      ),
    );
  }

  Future<void> _openPrivacyPolicy() async {
    await showClayDialog<void>(
      context: context,
      builder: (_) => const GdprPolicyDialog(),
    );
  }

  Future<void> _confirmDelete(QrLink link) async {
    final dashVm = _vm;
    final confirmed = await showClayDialog<bool>(
      context: context,
      builder: (_) => ConfirmDangerDialog(
        title: 'Delete QR Link',
        message:
            'Permanently delete "${link.title}" (/r/${link.slug})?\n\n'
            'Printed QR codes pointing to this Redirect URL will stop redirecting, and '
            'this frees 1 of your ${dashVm.maxQuota} Free Quota QR Links.',
        confirmLabel: 'Delete QR Link',
      ),
    );
    if (confirmed != true) return;

    try {
      await dashVm.deleteLink(link.slug);
      if (mounted) ClayToast.show(context, 'Deleted /r/${link.slug}');
    } catch (e) {
      if (mounted) {
        ClayToast.show(context, 'Failed to delete QR Link: $e', error: true);
      }
    }
  }

  Future<void> _copyRedirectUrl(QrLink link) async {
    await _vm.copyRedirectUrl(link);
    if (mounted) ClayToast.show(context, 'Copied ${link.redirectUrl}');
  }

  Future<void> _handleRefresh() async {
    final remaining = _vm.refreshCooldownRemainingSeconds;
    if (_vm.hasLoadedOnce && remaining > 0) {
      ClayToast.show(
        context,
        'Stats updated recently. Wait ${remaining}s before refreshing again.',
      );
      return;
    }
    await _vm.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AmbientBackground(
        child: Stack(
          children: [
            // 1. Full-height workspace list gliding underneath the floating navbar.
            // Select strictly whether to show the initial full-screen spinner so
            // subsequent manual refreshes never rebuild the scrollable workspace.
            Positioned.fill(
              child: Selector<DashboardViewModel, bool>(
                selector: (_, vm) => !vm.hasLoadedOnce && vm.isLoading,
                builder: (context, showInitialSpinner, _) {
                  if (showInitialSpinner) {
                    return const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 3.5,
                        color: AppColors.primary,
                      ),
                    );
                  }
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppDimensions.maxContentWidth,
                      ),
                      child: CustomScrollView(
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(24, 112, 24, 0),
                            sliver: SliverToBoxAdapter(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const _DashboardHeaderSection(),
                                  const SizedBox(height: 22),
                                  const _DashboardAlertsSection(),
                                  const _DashboardKpiSection(),
                                  const SizedBox(height: 24),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _DashboardSearchBar(
                                          controller: _searchController,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      _DashboardRefreshButton(
                                        onRefresh: _handleRefresh,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 22),
                                ],
                              ),
                            ),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(24, 0, 24, 48),
                            sliver: _DashboardLinksSliver(
                              onCreateLink: _openCreateOrEdit,
                              onCopyUrl: _copyRedirectUrl,
                              onOpenStudio: _openQrStudio,
                              onEdit: (link) =>
                                  _openCreateOrEdit(existing: link),
                              onDelete: _confirmDelete,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // 2. Sticky floating clay navbar on top.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Selector<
                  DashboardViewModel,
                  ({
                    bool isLoading,
                    bool isQuotaReached,
                    String lastRefreshed,
                  })>(
                selector: (_, vm) => (
                  isLoading: vm.isLoading,
                  isQuotaReached: vm.isQuotaReached,
                  lastRefreshed: vm.formattedLastRefreshed,
                ),
                builder: (context, state, _) => DashboardNavbar(
                  ownerEmail: context.read<DashboardViewModel>().ownerEmail,
                  isLoading: state.isLoading,
                  isQuotaReached: state.isQuotaReached,
                  maxQuota: context.read<DashboardViewModel>().maxQuota,
                  lastRefreshedLabel: state.lastRefreshed,
                  onRefresh: _handleRefresh,
                  onCreateLink: _openCreateOrEdit,
                  onOpenAccount: _openAccountSettings,
                  onOpenPrivacy: _openPrivacyPolicy,
                  onSignOut: context.read<AuthViewModel>().signOut,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardHeaderSection extends StatelessWidget {
  const _DashboardHeaderSection();

  @override
  Widget build(BuildContext context) {
    return Selector<
        DashboardViewModel,
        ({
          String lastRefreshed,
          int usedQuota,
          int maxQuota,
          double quotaProgress,
          bool isQuotaReached,
        })>(
      selector: (_, vm) => (
        lastRefreshed: vm.formattedLastRefreshed,
        usedQuota: vm.usedQuota,
        maxQuota: vm.maxQuota,
        quotaProgress: vm.quotaProgress,
        isQuotaReached: vm.isQuotaReached,
      ),
      builder: (context, s, _) => Wrap(
        spacing: 16,
        runSpacing: 14,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'My QR Links',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.9,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                s.lastRefreshed.isNotEmpty
                    ? 'Updated ${s.lastRefreshed} · Refresh anytime for the latest anonymous scan counts.'
                    : 'Every scan routes via <15 KB /r/<slug> with zero cookies.',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: AppDimensions.fontBody,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          QuotaMeterPanel(
            usedQuota: s.usedQuota,
            maxQuota: s.maxQuota,
            progress: s.quotaProgress,
            isReached: s.isQuotaReached,
          ),
        ],
      ),
    );
  }
}

class _DashboardAlertsSection extends StatelessWidget {
  const _DashboardAlertsSection();

  @override
  Widget build(BuildContext context) {
    return Selector<DashboardViewModel,
        ({String? errorMessage, bool isQuotaReached, int maxQuota})>(
      selector: (_, vm) => (
        errorMessage: vm.errorMessage,
        isQuotaReached: vm.isQuotaReached,
        maxQuota: vm.maxQuota,
      ),
      builder: (context, alerts, _) => Column(
        children: [
          if (alerts.errorMessage != null) ...[
            ClayWell.coral(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.coralDeep,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      alerts.errorMessage!,
                      style: const TextStyle(
                        color: AppColors.coralDeep,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  ClayButton.text(
                    label: 'Retry',
                    size: ClayButtonSize.compact,
                    danger: true,
                    onPressed: () =>
                        context.read<DashboardViewModel>().refresh(force: true),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (alerts.isQuotaReached) ...[
            ClayWell.butter(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: AppColors.goldDeep,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Free Quota reached (${alerts.maxQuota} / ${alerts.maxQuota}). '
                      'You can edit any existing QR Link anytime, or delete one to free space.',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: AppDimensions.fontBody,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}

class _DashboardKpiSection extends StatelessWidget {
  const _DashboardKpiSection();

  @override
  Widget build(BuildContext context) {
    return Selector<
        DashboardViewModel,
        ({
          int activeCount,
          int totalLinks,
          int totalScans,
          int iosScans,
          int androidScans,
        })>(
      selector: (_, vm) => (
        activeCount: vm.activeCount,
        totalLinks: vm.allLinks.length,
        totalScans: vm.totalScans,
        iosScans: vm.iosScans,
        androidScans: vm.androidScans,
      ),
      builder: (context, kpis, _) {
        final cards = [
          MetricClayCard(
            label: 'Active QR Links',
            value: '${kpis.activeCount} / ${kpis.totalLinks}',
            asset: 'assets/clay/metric_links.png',
            fallbackIcon: Icons.link_rounded,
          ),
          MetricClayCard(
            label: 'Total scans',
            value: '${kpis.totalScans}',
            asset: 'assets/clay/metric_scans.png',
            fallbackIcon: Icons.qr_code_scanner_rounded,
          ),
          MetricClayCard(
            label: 'iOS scans',
            value: '${kpis.iosScans}',
            asset: 'assets/clay/metric_ios.png',
            fallbackIcon: Icons.phone_iphone_rounded,
          ),
          MetricClayCard(
            label: 'Android scans',
            value: '${kpis.androidScans}',
            asset: 'assets/clay/metric_android.png',
            fallbackIcon: Icons.android_rounded,
          ),
        ];

        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 760) {
              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (var i = 0; i < cards.length; i++)
                    SizedBox(
                      width: (constraints.maxWidth - 14) / 2,
                      child: cards[i],
                    ),
                ],
              );
            }
            return Row(
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  Expanded(child: cards[i]),
                  if (i < cards.length - 1) const SizedBox(width: 16),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

class _DashboardSearchBar extends StatelessWidget {
  const _DashboardSearchBar({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Selector<DashboardViewModel, bool>(
      selector: (_, vm) => vm.searchQuery.isNotEmpty,
      builder: (context, hasQuery, _) => ClayField(
        controller: controller,
        hint: 'Search by Slug, name, or Destination URL...',
        onChanged: context.read<DashboardViewModel>().setSearchQuery,
        prefix: const Icon(
          Icons.search_rounded,
          size: 19,
          color: AppColors.textMuted,
        ),
        suffix: hasQuery
            ? ClayIconButton(
                icon: Icons.close_rounded,
                flat: true,
                size: 32,
                iconSize: 16,
                onPressed: () {
                  controller.clear();
                  context.read<DashboardViewModel>().setSearchQuery('');
                },
              )
            : null,
      ),
    );
  }
}

class _DashboardRefreshButton extends StatelessWidget {
  const _DashboardRefreshButton({required this.onRefresh});

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Selector<DashboardViewModel, bool>(
      selector: (_, vm) => vm.isLoading,
      builder: (context, isLoading, _) => ClayButton.neutral(
        label: 'Refresh stats',
        icon: Icons.refresh_rounded,
        busy: isLoading,
        onPressed: isLoading ? null : onRefresh,
      ),
    );
  }
}

class _DashboardLinksSliver extends StatelessWidget {
  const _DashboardLinksSliver({
    required this.onCreateLink,
    required this.onCopyUrl,
    required this.onOpenStudio,
    required this.onEdit,
    required this.onDelete,
  });

  final VoidCallback onCreateLink;
  final ValueChanged<QrLink> onCopyUrl;
  final ValueChanged<QrLink> onOpenStudio;
  final ValueChanged<QrLink> onEdit;
  final ValueChanged<QrLink> onDelete;

  @override
  Widget build(BuildContext context) {
    return Selector<DashboardViewModel,
        ({bool isAllEmpty, List<QrLink> links, String searchQuery})>(
      selector: (_, vm) => (
        isAllEmpty: vm.allLinks.isEmpty,
        links: vm.filteredLinks,
        searchQuery: vm.searchQuery,
      ),
      builder: (context, listState, _) {
        if (listState.isAllEmpty) {
          return SliverToBoxAdapter(
            child: DashboardEmptyState(onCreateLink: onCreateLink),
          );
        }
        if (listState.links.isEmpty) {
          return SliverToBoxAdapter(
            child: ClayPanel(
              padding: const EdgeInsets.all(40),
              alignment: Alignment.center,
              child: Text(
                'No QR Links match "${listState.searchQuery}".',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: AppDimensions.fontLg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          );
        }
        final links = listState.links;
        return SliverList.separated(
          itemCount: links.length,
          separatorBuilder: (_, __) => const SizedBox(height: 16),
          itemBuilder: (context, index) {
            final link = links[index];
            return QrLinkClayCard(
              key: ValueKey(link.slug),
              link: link,
              onCopyUrl: () => onCopyUrl(link),
              onOpenStudio: () => onOpenStudio(link),
              onEdit: () => onEdit(link),
              onDelete: () => onDelete(link),
            );
          },
        );
      },
    );
  }
}
