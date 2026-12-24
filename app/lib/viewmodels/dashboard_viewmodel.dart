import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/app_config.dart';
import '../models/qr_design_config.dart';
import '../models/qr_link.dart';
import '../repositories/qr_link_repository.dart';
import '../services/clipboard_service.dart';
import '../services/file_download_service.dart';

/// MVVM ViewModel for the authenticated user's multi-tenant QR workspace.
/// Optimized for Spark Plan scale: fetches via on-demand `get()` + manual
/// Refresh + optimistic local updates (zero persistent read streams).
class DashboardViewModel extends ChangeNotifier {
  DashboardViewModel({
    required QrLinkRepository repository,
    required this.ownerId,
    required this.ownerEmail,
    ClipboardService clipboardService = const ClipboardService(),
    FileDownloadService fileDownloadService = const FileDownloadService(),
    DateTime Function()? clock,
  })  : _repository = repository,
        _clipboardService = clipboardService,
        _fileDownloadService = fileDownloadService,
        _clock = clock ?? DateTime.now;

  /// Minimum interval between manual Firestore refresh calls to protect the
  /// free Spark Plan daily read quota from accidental rapid-click bursts.
  static const Duration refreshCooldown = Duration(seconds: 15);

  final QrLinkRepository _repository;
  final ClipboardService _clipboardService;
  final FileDownloadService _fileDownloadService;
  final DateTime Function() _clock;
  final String ownerId;
  final String ownerEmail;

  List<QrLink> _links = const [];
  List<QrLink>? _cachedFilteredLinks;
  List<QrLink>? _cachedFilteredSource;
  String? _cachedFilteredQuery;
  String _searchQuery = '';
  bool _isLoading = false;
  bool _hasLoadedOnce = false;
  String? _errorMessage;
  DateTime? _lastRefreshedAt;

  List<QrLink> get allLinks => _links;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  bool get hasLoadedOnce => _hasLoadedOnce;
  String? get errorMessage => _errorMessage;
  DateTime? get lastRefreshedAt => _lastRefreshedAt;

  String get formattedLastRefreshed {
    final dt = _lastRefreshedAt;
    if (dt == null) return '';
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  Future<void> copyRedirectUrl(QrLink link) =>
      _clipboardService.copyText(link.redirectUrl);

  int get usedQuota => _links.length;
  int get maxQuota => AppConfig.maxQrLinksPerAccount;
  bool get isQuotaReached => usedQuota >= maxQuota;
  double get quotaProgress => (usedQuota / maxQuota).clamp(0.0, 1.0);

  int get activeCount => _links.where((e) => e.isActive).length;
  int get totalScans => _links.fold<int>(0, (acc, e) => acc + e.totalScans);
  int get iosScans => _links.fold<int>(0, (acc, e) => acc + e.iosScans);
  int get androidScans => _links.fold<int>(0, (acc, e) => acc + e.androidScans);

  List<QrLink> get filteredLinks {
    final q = _searchQuery.trim().toLowerCase();
    final cached = _cachedFilteredLinks;
    if (cached != null &&
        identical(_cachedFilteredSource, _links) &&
        _cachedFilteredQuery == q) {
      return cached;
    }
    final result = q.isEmpty
        ? _links
        : _links.where((link) {
            return link.slug.toLowerCase().contains(q) ||
                link.title.toLowerCase().contains(q) ||
                link.webUrl.toLowerCase().contains(q) ||
                link.iosUrl.toLowerCase().contains(q) ||
                link.androidUrl.toLowerCase().contains(q);
          }).toList();
    _cachedFilteredSource = _links;
    _cachedFilteredQuery = q;
    _cachedFilteredLinks = result;
    return result;
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  /// Remaining seconds before the next manual refresh is allowed (`0` when ready).
  int get refreshCooldownRemainingSeconds {
    final last = _lastRefreshedAt;
    if (!_hasLoadedOnce || last == null) return 0;
    final elapsed = _clock().difference(last);
    if (elapsed >= refreshCooldown) return 0;
    final remainingMs = refreshCooldown.inMilliseconds - elapsed.inMilliseconds;
    return (remainingMs / 1000).ceil().clamp(1, refreshCooldown.inSeconds);
  }

  bool get canRefresh => !_isLoading && refreshCooldownRemainingSeconds == 0;

  /// Loads or refreshes links on demand via a single Spark-friendly `.get()`.
  /// Returns `false` when throttled by the 15-second anti-burst cooldown.
  Future<bool> refresh({bool force = false}) async {
    if (_isLoading) return false;
    if (!force && refreshCooldownRemainingSeconds > 0) {
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _links = await _repository.fetchUserLinks(ownerId);
      _hasLoadedOnce = true;
      _lastRefreshedAt = _clock();
      return true;
    } catch (e) {
      _errorMessage = 'Could not load your QR Links: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<QrLink> createLink({
    required String slug,
    required String title,
    required String webUrl,
    required String iosUrl,
    required String androidUrl,
    required bool isActive,
  }) async {
    final created = await _repository.createLink(
      ownerId: ownerId,
      slug: slug,
      title: title,
      webUrl: webUrl,
      iosUrl: iosUrl,
      androidUrl: androidUrl,
      isActive: isActive,
    );
    _links = [created, ..._links];
    notifyListeners();
    return created;
  }

  Future<void> updateLink({
    required String slug,
    required String title,
    required String webUrl,
    required String iosUrl,
    required String androidUrl,
    required bool isActive,
  }) async {
    await _repository.updateLink(
      slug: slug,
      title: title,
      webUrl: webUrl,
      iosUrl: iosUrl,
      androidUrl: androidUrl,
      isActive: isActive,
    );
    _links = _links.map((link) {
      if (link.slug != slug) return link;
      return link.copyWith(
        title: title.trim(),
        webUrl: webUrl.trim(),
        iosUrl: iosUrl.trim(),
        androidUrl: androidUrl.trim(),
        isActive: isActive,
        updatedAt: _clock(),
      );
    }).toList();
    notifyListeners();
  }

  Future<void> saveLinkDesign({
    required String slug,
    required QrDesignConfig design,
  }) async {
    await _repository.saveDesign(slug: slug, design: design);
    _links = _links.map((link) {
      if (link.slug != slug) return link;
      return link.copyWith(design: design, updatedAt: _clock());
    }).toList();
    notifyListeners();
  }

  Future<void> deleteLink(String slug) async {
    await _repository.deleteLink(ownerId: ownerId, slug: slug);
    _links = _links.where((link) => link.slug != slug).toList();
    notifyListeners();
  }

  /// GDPR Art. 20 Right to Data Portability: exports all account QR data as JSON.
  void exportMyDataAsJson() {
    final payload = {
      'exportedAt': _clock().toUtc().toIso8601String(),
      'platform': AppConfig.appName,
      'gdprNotice':
          'Contains only account-owned QR routing configs and anonymous aggregate scan counters. Zero scanner PII is ever collected.',
      'account': {
        'uid': ownerId,
        'email': ownerEmail,
        'quotaUsed': usedQuota,
        'quotaLimit': maxQuota,
      },
      'qrLinks': _links.map((l) => l.toExportJson()).toList(),
    };

    const encoder = JsonEncoder.withIndent('  ');
    final bytes = Uint8List.fromList(utf8.encode(encoder.convert(payload)));
    _fileDownloadService.downloadBytes(
      bytes: bytes,
      fileName: 'kursorqr-gdpr-export.json',
      mimeType: 'application/json;charset=utf-8',
    );
  }
}
