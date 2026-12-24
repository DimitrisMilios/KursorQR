import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kursorqr/core/app_config.dart';
import 'package:kursorqr/models/qr_design_config.dart';
import 'package:kursorqr/models/qr_link.dart';
import 'package:kursorqr/repositories/qr_link_repository.dart';
import 'package:kursorqr/services/clipboard_service.dart';
import 'package:kursorqr/services/file_download_service.dart';
import 'package:kursorqr/viewmodels/dashboard_viewmodel.dart';
import 'package:kursorqr/viewmodels/qr_link_form_viewmodel.dart';

class _FakeClipboardService extends ClipboardService {
  final List<String> copied = [];

  @override
  Future<void> copyText(String text) async {
    copied.add(text);
  }
}

class _DownloadedFile {
  const _DownloadedFile({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String fileName;
  final String mimeType;
}

class _FakeFileDownloadService extends FileDownloadService {
  final List<_DownloadedFile> downloads = [];

  @override
  void downloadBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) {
    downloads.add(
      _DownloadedFile(bytes: bytes, fileName: fileName, mimeType: mimeType),
    );
  }
}

class _FakeQrLinkRepository implements QrLinkRepository {
  _FakeQrLinkRepository([List<QrLink> initial = const []])
      : storedLinks = List<QrLink>.from(initial);

  List<QrLink> storedLinks;
  int fetchCalls = 0;
  Object? nextFetchError;
  Object? nextCreateError;
  Object? nextUpdateError;
  Completer<void>? pendingFetch;

  String? lastUpdatedSlug;
  QrDesignConfig? lastSavedDesign;
  String? lastDeletedSlug;

  @override
  Future<List<QrLink>> fetchUserLinks(String ownerId) async {
    fetchCalls += 1;
    final pending = pendingFetch;
    if (pending != null) {
      pendingFetch = null;
      await pending.future;
    }
    final err = nextFetchError;
    if (err != null) {
      nextFetchError = null;
      throw err;
    }
    return List<QrLink>.from(storedLinks);
  }

  @override
  Future<QrLink> createLink({
    required String ownerId,
    required String slug,
    required String title,
    required String webUrl,
    required String iosUrl,
    required String androidUrl,
    required bool isActive,
    QrDesignConfig design = const QrDesignConfig(),
  }) async {
    final err = nextCreateError;
    if (err != null) {
      nextCreateError = null;
      throw err;
    }
    final created = QrLink(
      slug: slug.trim().toLowerCase(),
      ownerId: ownerId,
      title: title.trim(),
      webUrl: webUrl.trim(),
      iosUrl: iosUrl.trim(),
      androidUrl: androidUrl.trim(),
      isActive: isActive,
      totalScans: 0,
      iosScans: 0,
      androidScans: 0,
      design: design,
    );
    storedLinks = [created, ...storedLinks];
    return created;
  }

  @override
  Future<void> updateLink({
    required String slug,
    required String title,
    required String webUrl,
    required String iosUrl,
    required String androidUrl,
    required bool isActive,
  }) async {
    final err = nextUpdateError;
    if (err != null) {
      nextUpdateError = null;
      throw err;
    }
    lastUpdatedSlug = slug;
  }

  @override
  Future<void> saveDesign({
    required String slug,
    required QrDesignConfig design,
  }) async {
    lastUpdatedSlug = slug;
    lastSavedDesign = design;
  }

  @override
  Future<void> deleteLink({
    required String ownerId,
    required String slug,
  }) async {
    lastDeletedSlug = slug;
    storedLinks = storedLinks.where((l) => l.slug != slug).toList();
  }

  @override
  Future<void> deleteAllUserData(String ownerId) async {
    storedLinks = [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

QrLink _sampleLink({
  required String slug,
  String title = 'Sample',
  String webUrl = 'https://example.com',
  String iosUrl = '',
  String androidUrl = '',
  bool isActive = true,
  int totalScans = 10,
  int iosScans = 4,
  int androidScans = 6,
}) {
  return QrLink(
    slug: slug,
    ownerId: 'uid-1',
    title: title,
    webUrl: webUrl,
    iosUrl: iosUrl,
    androidUrl: androidUrl,
    isActive: isActive,
    totalScans: totalScans,
    iosScans: iosScans,
    androidScans: androidScans,
  );
}

void main() {
  group('DashboardViewModel memoization, CRUD, KPIs, and services', () {
    test(
        'filteredLinks returns identical list instance across unrelated notifications and updates on search/CRUD',
        () async {
      final repo = _FakeQrLinkRepository([
        _sampleLink(
          slug: 'alpha',
          title: 'Launch Poster',
          webUrl: 'https://alpha.example.com',
          iosUrl: 'https://apps.apple.com/app/id111',
        ),
        _sampleLink(
          slug: 'beta',
          title: 'Menu Card',
          webUrl: 'https://beta.example.com',
          androidUrl: 'https://play.google.com/store/apps/details?id=com.beta',
        ),
      ]);
      final vm = DashboardViewModel(
        repository: repo,
        ownerId: 'uid-1',
        ownerEmail: 'owner@example.com',
        clock: () => DateTime(2026, 12, 24, 9, 5, 3),
      );
      addTearDown(vm.dispose);

      await vm.refresh();
      final unfiltered1 = vm.filteredLinks;
      expect(unfiltered1, hasLength(2));

      // Non-empty query matches across slug/title/URLs (trimmed, case-insensitive).
      vm.setSearchQuery('  ALPHA  ');
      final filtered1 = vm.filteredLinks;
      expect(filtered1.map((l) => l.slug), ['alpha']);

      // Unrelated notification (in-flight refresh + error) returns IDENTICAL list reference.
      final pending = Completer<void>();
      repo.pendingFetch = pending;
      repo.nextFetchError = 'network down';
      final refreshFuture = vm.refresh(force: true);
      expect(identical(vm.filteredLinks, filtered1), isTrue);

      pending.complete();
      await refreshFuture;
      expect(vm.errorMessage, contains('QR Links'));
      expect(identical(vm.filteredLinks, filtered1), isTrue);

      // Whitespace-equivalent query returns the cached list instance.
      vm.setSearchQuery('alpha');
      expect(identical(vm.filteredLinks, filtered1), isTrue);

      // Matching Android destination URL recomputes accurately.
      vm.setSearchQuery('play.google.com');
      final androidFiltered = vm.filteredLinks;
      expect(androidFiltered.map((l) => l.slug), ['beta']);
      expect(identical(androidFiltered, filtered1), isFalse);

      // CRUD mutation invalidates cached list.
      await vm.createLink(
        slug: 'gamma',
        title: 'Gamma Promo',
        webUrl: 'https://play.google.com/store/apps/details?id=com.gamma',
        iosUrl: '',
        androidUrl: '',
        isActive: true,
      );
      final afterCreate = vm.filteredLinks;
      expect(afterCreate.map((l) => l.slug), ['gamma', 'beta']);
      expect(identical(afterCreate, androidFiltered), isFalse);

      // Clearing search returns all links identically across unrelated notifications.
      vm.setSearchQuery('');
      final unfiltered2 = vm.filteredLinks;
      expect(unfiltered2.map((l) => l.slug), ['gamma', 'alpha', 'beta']);
      expect(identical(unfiltered2, vm.allLinks), isTrue);
    });

    test('computes KPIs, Free Quota progress, and formattedLastRefreshed',
        () async {
      final now = DateTime(2026, 12, 24, 9, 5, 3);
      final repo = _FakeQrLinkRepository([
        _sampleLink(
          slug: 'one',
          isActive: true,
          totalScans: 30,
          iosScans: 12,
          androidScans: 18,
        ),
        _sampleLink(
          slug: 'two',
          isActive: false,
          totalScans: 15,
          iosScans: 5,
          androidScans: 10,
        ),
      ]);
      final vm = DashboardViewModel(
        repository: repo,
        ownerId: 'uid-1',
        ownerEmail: 'owner@example.com',
        clock: () => now,
      );
      addTearDown(vm.dispose);

      expect(vm.formattedLastRefreshed, '');
      await vm.refresh();

      expect(vm.formattedLastRefreshed, '09:05:03');
      expect(vm.usedQuota, 2);
      expect(vm.maxQuota, AppConfig.maxQrLinksPerAccount);
      expect(vm.isQuotaReached, isFalse);
      expect(vm.quotaProgress, closeTo(2 / AppConfig.maxQrLinksPerAccount, 1e-6));
      expect(vm.activeCount, 1);
      expect(vm.totalScans, 45);
      expect(vm.iosScans, 17);
      expect(vm.androidScans, 28);
    });

    test(
        'optimistic createLink, updateLink, saveLinkDesign, and deleteLink update local state',
        () async {
      final now = DateTime(2026, 12, 24, 14, 0, 0);
      final repo = _FakeQrLinkRepository();
      final vm = DashboardViewModel(
        repository: repo,
        ownerId: 'uid-1',
        ownerEmail: 'owner@example.com',
        clock: () => now,
      );
      addTearDown(vm.dispose);

      var notifications = 0;
      vm.addListener(() => notifications += 1);

      final created = await vm.createLink(
        slug: 'promo',
        title: 'Promo QR',
        webUrl: 'https://example.com/promo',
        iosUrl: '',
        androidUrl: '',
        isActive: true,
      );
      expect(created.slug, 'promo');
      expect(vm.usedQuota, 1);
      expect(notifications, 1);

      await vm.updateLink(
        slug: 'promo',
        title: '  Updated Promo  ',
        webUrl: '  https://example.com/v2  ',
        iosUrl: '  https://apps.apple.com/app/id99  ',
        androidUrl: '',
        isActive: false,
      );
      expect(repo.lastUpdatedSlug, 'promo');
      expect(vm.allLinks.single.title, 'Updated Promo');
      expect(vm.allLinks.single.webUrl, 'https://example.com/v2');
      expect(vm.allLinks.single.isActive, isFalse);
      expect(vm.allLinks.single.updatedAt, now);
      expect(notifications, 2);

      const newDesign = QrDesignConfig(
        fgColor: Color(0xFF112233),
        useGradient: true,
      );
      await vm.saveLinkDesign(slug: 'promo', design: newDesign);
      expect(repo.lastSavedDesign, newDesign);
      expect(vm.allLinks.single.design, newDesign);
      expect(vm.allLinks.single.updatedAt, now);
      expect(notifications, 3);

      await vm.deleteLink('promo');
      expect(repo.lastDeletedSlug, 'promo');
      expect(vm.allLinks, isEmpty);
      expect(vm.usedQuota, 0);
      expect(notifications, 4);
    });

    test('refresh error sets canonical QR Links message and keeps hasLoadedOnce false initially',
        () async {
      final repo = _FakeQrLinkRepository()..nextFetchError = 'offline';
      final vm = DashboardViewModel(
        repository: repo,
        ownerId: 'uid-1',
        ownerEmail: 'owner@example.com',
      );
      addTearDown(vm.dispose);

      expect(await vm.refresh(), isFalse);
      expect(vm.hasLoadedOnce, isFalse);
      expect(vm.isLoading, isFalse);
      expect(vm.errorMessage, 'Could not load your QR Links: offline');
    });

    test('refresh enforces 15s cooldown, rejects overlapping calls, and supports force',
        () async {
      var now = DateTime(2026, 12, 24, 12, 0, 0);
      final repo = _FakeQrLinkRepository();
      final vm = DashboardViewModel(
        repository: repo,
        ownerId: 'uid-1',
        ownerEmail: 'owner@example.com',
        clock: () => now,
      );
      addTearDown(vm.dispose);

      // Overlapping call is rejected while first refresh is in flight.
      final pending = Completer<void>();
      repo.pendingFetch = pending;
      final first = vm.refresh();
      expect(vm.isLoading, isTrue);
      expect(await vm.refresh(force: true), isFalse);
      pending.complete();
      expect(await first, isTrue);
      expect(repo.fetchCalls, 1);

      // Cooldown blocks normal refresh but force bypasses it.
      now = now.add(const Duration(seconds: 4));
      expect(vm.refreshCooldownRemainingSeconds, 11);
      expect(await vm.refresh(), isFalse);
      expect(repo.fetchCalls, 1);
      expect(await vm.refresh(force: true), isTrue);
      expect(repo.fetchCalls, 2);

      // After full cooldown passes, normal refresh succeeds.
      now = now.add(const Duration(seconds: 15));
      expect(vm.canRefresh, isTrue);
      expect(await vm.refresh(), isTrue);
      expect(repo.fetchCalls, 3);
    });

    test('copyRedirectUrl delegates redirect URL to ClipboardService', () async {
      final clipboard = _FakeClipboardService();
      final vm = DashboardViewModel(
        repository: _FakeQrLinkRepository(),
        clipboardService: clipboard,
        ownerId: 'uid-1',
        ownerEmail: 'owner@example.com',
      );
      addTearDown(vm.dispose);

      final link = _sampleLink(slug: 'demo-qr');
      await vm.copyRedirectUrl(link);
      expect(clipboard.copied, [link.redirectUrl]);
    });

    test('exportMyDataAsJson delegates structured JSON with clock timestamp',
        () async {
      final now = DateTime.utc(2026, 12, 24, 10, 30, 0);
      final downloads = _FakeFileDownloadService();
      final vm = DashboardViewModel(
        repository: _FakeQrLinkRepository([_sampleLink(slug: 'export-me')]),
        fileDownloadService: downloads,
        ownerId: 'uid-1',
        ownerEmail: 'owner@example.com',
        clock: () => now,
      );
      addTearDown(vm.dispose);

      await vm.refresh();
      vm.exportMyDataAsJson();

      expect(downloads.downloads, hasLength(1));
      final decoded =
          jsonDecode(utf8.decode(downloads.downloads.single.bytes))
              as Map<String, dynamic>;
      expect(decoded['exportedAt'], '2026-12-24T10:30:00.000Z');
      expect((decoded['account'] as Map<String, dynamic>)['quotaUsed'], 1);
      expect(
        ((decoded['qrLinks'] as List<dynamic>).single
            as Map<String, dynamic>)['slug'],
        'export-me',
      );
    });
  });

  group('QrLinkFormViewModel stateful submission', () {
    test('create flow validates fields, clears errors on edit, regenerates slug, and creates link',
        () async {
      final repo = _FakeQrLinkRepository();
      final dashVm = DashboardViewModel(
        repository: repo,
        ownerId: 'uid-1',
        ownerEmail: 'owner@example.com',
      );
      final formVm = QrLinkFormViewModel(dashboardViewModel: dashVm);
      addTearDown(formVm.dispose);
      addTearDown(dashVm.dispose);

      final initialSlug = formVm.slug;
      expect(QrLinkFormViewModel.validateSlug(initialSlug), isNull);

      final regenerated = formVm.regenerateSlug();
      expect(QrLinkFormViewModel.validateSlug(regenerated), isNull);

      // Invalid fields fail without calling repository.
      formVm.setSlug('ab');
      formVm.setIosUrl('ftp://invalid.example.com');
      expect(await formVm.submit(), isNull);
      expect(formVm.slugError, isNotNull);
      expect(formVm.titleError, isNotNull);
      expect(formVm.webUrlError, isNotNull);
      expect(formVm.iosUrlError, isNotNull);
      expect(dashVm.allLinks, isEmpty);

      // Editing clears individual field error immediately.
      formVm.setSlug('LAUNCH-QR');
      expect(formVm.slugError, isNull);
      formVm.setTitle('Launch QR');
      expect(formVm.titleError, isNull);
      formVm.setWebUrl('https://kursorqr.web.app');
      expect(formVm.webUrlError, isNull);
      formVm.setIosUrl('');
      expect(formVm.iosUrlError, isNull);
      formVm.setAndroidUrl('market://details?id=app.kursorqr');
      formVm.setActive(false);

      // Repository failure populates submitError and resets isSaving.
      repo.nextCreateError = const QrQuotaException('Slug already taken');
      expect(await formVm.submit(), isNull);
      expect(formVm.submitError, 'Slug already taken');
      expect(formVm.isSaving, isFalse);

      // Successful submission returns normalized slug and updates DashboardViewModel.
      final saved = await formVm.submit();
      expect(saved, 'launch-qr');
      expect(formVm.submitError, isNull);
      expect(formVm.isSaving, isFalse);
      expect(dashVm.allLinks.single.slug, 'launch-qr');
      expect(dashVm.allLinks.single.isActive, isFalse);
    });

    test('edit flow locks slug regeneration and updates existing QR Link',
        () async {
      final repo = _FakeQrLinkRepository([
        _sampleLink(
          slug: 'fixed-slug',
          title: 'Old Title',
          webUrl: 'https://old.example.com',
        ),
      ]);
      final dashVm = DashboardViewModel(
        repository: repo,
        ownerId: 'uid-1',
        ownerEmail: 'owner@example.com',
      );
      await dashVm.refresh();

      final formVm = QrLinkFormViewModel(
        dashboardViewModel: dashVm,
        existing: dashVm.allLinks.single,
      );
      addTearDown(formVm.dispose);
      addTearDown(dashVm.dispose);

      expect(formVm.isEditing, isTrue);
      expect(formVm.regenerateSlug(), 'fixed-slug');

      formVm.setTitle('New Title');
      formVm.setWebUrl('https://new.example.com');
      final saved = await formVm.submit();
      expect(saved, 'fixed-slug');
      expect(repo.lastUpdatedSlug, 'fixed-slug');
      expect(dashVm.allLinks.single.title, 'New Title');
      expect(dashVm.allLinks.single.webUrl, 'https://new.example.com');
    });
  });
}
