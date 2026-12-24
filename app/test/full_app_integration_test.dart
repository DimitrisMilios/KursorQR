import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kursorqr/app.dart';
import 'package:kursorqr/core/app_config.dart';
import 'package:kursorqr/core/qr_icon_catalog.dart';
import 'package:kursorqr/models/auth_user.dart';
import 'package:kursorqr/models/qr_design_config.dart';
import 'package:kursorqr/models/qr_link.dart';
import 'package:kursorqr/repositories/auth_repository.dart';
import 'package:kursorqr/repositories/qr_link_repository.dart';
import 'package:kursorqr/services/clipboard_service.dart';
import 'package:kursorqr/services/file_download_service.dart';
import 'package:kursorqr/services/local_image_picker_service.dart';
import 'package:kursorqr/services/qr_render_service.dart';
import 'package:kursorqr/views/dashboard/dashboard_screen.dart';
import 'package:kursorqr/views/dashboard/qr_link_clay_card.dart';
import 'package:kursorqr/views/dialogs/account_settings_dialog.dart';
import 'package:kursorqr/views/dialogs/auth_dialog.dart';
import 'package:kursorqr/views/dialogs/gdpr_policy_dialog.dart';
import 'package:kursorqr/views/dialogs/qr_link_form_dialog.dart';
import 'package:kursorqr/views/dialogs/qr_studio_dialog.dart';
import 'package:kursorqr/views/landing/gdpr_floating_banner.dart';
import 'package:kursorqr/views/landing/instant_qr_sandbox.dart';
import 'package:kursorqr/views/landing/landing_hero_section.dart';
import 'package:kursorqr/views/landing/landing_page.dart';
import 'package:kursorqr/views/verify_email_screen.dart';
import 'package:kursorqr/widgets/clay/clay.dart';
import 'package:kursorqr/widgets/shared/ambient_background.dart';

class _DownloadedArtifact {
  const _DownloadedArtifact({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String fileName;
  final String mimeType;
}

class _InMemoryAuthRepository implements AuthRepository {
  _InMemoryAuthRepository({this.verifiedOnReload = true});

  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();
  AuthUser? _currentUser;
  bool verifiedOnReload;
  bool accountDeleted = false;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Stream<AuthUser?> authStateChanges() => _controller.stream;

  void emit(AuthUser? user) {
    _currentUser = user;
    _controller.add(user);
  }

  @override
  Future<AuthUser?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final user = AuthUser(
      uid: 'uid-integration',
      email: email.trim(),
      emailVerified: false,
    );
    emit(user);
    return user;
  }

  @override
  Future<AuthUser?> signInWithGoogle() async {
    const user = AuthUser(
      uid: 'uid-google',
      email: 'google@example.com',
      emailVerified: true,
    );
    emit(user);
    return user;
  }

  @override
  Future<AuthUser?> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    final user = AuthUser(
      uid: 'uid-integration',
      email: email.trim(),
      emailVerified: false,
    );
    emit(user);
    return user;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<void> sendEmailVerification() async {}

  @override
  Future<AuthUser?> reloadAndRefreshUser() async {
    final current = _currentUser;
    if (current == null) return null;
    final next = AuthUser(
      uid: current.uid,
      email: current.email,
      emailVerified: verifiedOnReload,
    );
    emit(next);
    return next;
  }

  @override
  Future<void> signOut() async => emit(null);

  @override
  Future<void> deleteCurrentUserAccount() async {
    accountDeleted = true;
    emit(null);
  }

  Future<void> close() => _controller.close();
}

class _InMemoryQrLinkRepository implements QrLinkRepository {
  _InMemoryQrLinkRepository([List<QrLink> seed = const []])
      : _links = List<QrLink>.from(seed);

  final List<QrLink> _links;
  final List<String> erasedOwners = [];
  int fetchCount = 0;

  List<QrLink> get links => List.unmodifiable(_links);

  @override
  Future<List<QrLink>> fetchUserLinks(String ownerId) async {
    fetchCount += 1;
    return _links.where((l) => l.ownerId == ownerId).toList();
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
    final normalized = slug.trim().toLowerCase();
    if (_links.any((l) => l.slug == normalized)) {
      throw QrQuotaException(
        'Slug "$normalized" is already taken. Try another slug or click shuffle.',
      );
    }
    final ownerCount = _links.where((l) => l.ownerId == ownerId).length;
    if (ownerCount >= AppConfig.maxQrLinksPerAccount) {
      throw const QrQuotaException(
        'Free Quota reached (${AppConfig.maxQrLinksPerAccount}/${AppConfig.maxQrLinksPerAccount} QR Links). '
        'Delete an unused QR Link first.',
      );
    }
    final created = QrLink(
      slug: normalized,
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
    _links.add(created);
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
    final idx = _links.indexWhere((l) => l.slug == slug);
    if (idx < 0) return;
    _links[idx] = _links[idx].copyWith(
      title: title.trim(),
      webUrl: webUrl.trim(),
      iosUrl: iosUrl.trim(),
      androidUrl: androidUrl.trim(),
      isActive: isActive,
    );
  }

  @override
  Future<void> saveDesign({
    required String slug,
    required QrDesignConfig design,
  }) async {
    final idx = _links.indexWhere((l) => l.slug == slug);
    if (idx < 0) return;
    _links[idx] = _links[idx].copyWith(design: design);
  }

  @override
  Future<void> deleteLink({
    required String ownerId,
    required String slug,
  }) async {
    _links.removeWhere((l) => l.ownerId == ownerId && l.slug == slug);
  }

  @override
  Future<void> deleteAllUserData(String ownerId) async {
    erasedOwners.add(ownerId);
    _links.removeWhere((l) => l.ownerId == ownerId);
  }
}

class _FakeClipboardService extends ClipboardService {
  const _FakeClipboardService(this.copied);

  final List<String> copied;

  @override
  Future<void> copyText(String text) async => copied.add(text);
}

class _FakeFileDownloadService extends FileDownloadService {
  final List<_DownloadedArtifact> artifacts = [];

  @override
  void downloadBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) {
    artifacts.add(
      _DownloadedArtifact(bytes: bytes, fileName: fileName, mimeType: mimeType),
    );
  }
}

class _FakeLocalImagePickerService extends LocalImagePickerService {
  PickedLocalImage? nextImage;

  @override
  Future<PickedLocalImage?> pickLocalLogoImage({required int maxBytes}) async =>
      nextImage;
}

class _FakeQrRenderService extends QrRenderService {
  int exportCalls = 0;

  @override
  Future<Uint8List?> renderBuiltInIconBadge(QrDesignConfig design) async =>
      null;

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

final Uint8List _tinyPng = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+X2dIAAAAASUVORK5CYII=',
  ),
);

QrLink _makeLink({
  required String slug,
  required String title,
  String ownerId = 'uid-integration',
  String webUrl = 'https://example.com',
  bool isActive = true,
  int totalScans = 0,
  int iosScans = 0,
  int androidScans = 0,
  QrDesignConfig design = const QrDesignConfig(),
}) =>
    QrLink(
      slug: slug,
      ownerId: ownerId,
      title: title,
      webUrl: webUrl,
      iosUrl: '',
      androidUrl: '',
      isActive: isActive,
      totalScans: totalScans,
      iosScans: iosScans,
      androidScans: androidScans,
      design: design,
    );

void _setDesktopViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1440, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void _assertNoRawOpacity(WidgetTester tester, {required String contextLabel}) {
  expect(
    find.byType(Opacity),
    findsNothing,
    reason: '$contextLabel must not contain raw Opacity saveLayers (ADR-0001).',
  );
  for (final element in find.byType(AnimatedOpacity).evaluate()) {
    final chain = <String>[];
    element.visitAncestorElements((ancestor) {
      chain.add(ancestor.widget.runtimeType.toString());
      return chain.length < 5;
    });
    final isFrameworkInputDecorator =
        chain.contains('_Decorator') || chain.contains('InputDecorator');
    expect(
      isFrameworkInputDecorator,
      isTrue,
      reason:
          '$contextLabel contains unexpected AnimatedOpacity under $chain (ADR-0001).',
    );
  }
}

Future<void> _pumpAndSettleFast(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
}

Future<Set<Type>> _captureRebuilds(
  WidgetTester tester,
  Future<void> Function() action,
) async {
  final rebuilt = <Type>{};
  final prev = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = (Element element, bool builtOnce) {
    rebuilt.add(element.widget.runtimeType);
    prev?.call(element, builtOnce);
  };
  try {
    await action();
    await tester.pump();
  } finally {
    debugOnRebuildDirtyWidget = prev;
  }
  return rebuilt;
}

void main() {
  testWidgets(
    'Full user journey: Landing -> Auth -> Verify -> Dashboard CRUD -> QR Studio -> Account & Privacy -> Erasure',
    (tester) async {
      _setDesktopViewport(tester);

      var now = DateTime.utc(2026, 6, 1, 12, 0, 0);
      final copied = <String>[];
      final authRepo = _InMemoryAuthRepository(verifiedOnReload: true);
      final qrRepo = _InMemoryQrLinkRepository([
        _makeLink(
          slug: 'alpha',
          title: 'Alpha Launch',
          webUrl: 'https://alpha.example.com',
          totalScans: 14,
          iosScans: 9,
          androidScans: 5,
        ),
        _makeLink(
          slug: 'beta',
          title: 'Beta Waitlist',
          webUrl: 'https://beta.example.com',
          isActive: false,
          totalScans: 6,
          iosScans: 2,
          androidScans: 4,
        ),
      ]);
      final downloads = _FakeFileDownloadService();
      final picker = _FakeLocalImagePickerService()
        ..nextImage = PickedLocalImage(fileName: 'brand.png', bytes: _tinyPng);
      final renderer = _FakeQrRenderService();

      addTearDown(authRepo.close);

      await tester.pumpWidget(
        KursorQrApp(
          authRepository: authRepo,
          qrLinkRepository: qrRepo,
          clipboardService: _FakeClipboardService(copied),
          fileDownloadService: downloads,
          localImagePickerService: picker,
          qrRenderService: renderer,
          clock: () => now,
        ),
      );
      authRepo.emit(null);
      await _pumpAndSettleFast(tester);

      // 1. Landing Page & Instant QR Studio invariants
      expect(find.byType(LandingPage), findsOneWidget);
      expect(find.byType(LandingHeroSection), findsOneWidget);
      expect(find.byType(InstantQrSandbox), findsOneWidget);
      expect(find.text('Instant QR Studio'), findsOneWidget);
      expect(find.text('Privacy & Cookies'), findsWidgets);
      expect(find.byType(AmbientBackground), findsOneWidget);
      final images = tester.widgetList<Image>(find.byType(Image));
      for (final img in images) {
        final provider = img.image;
        final inner = provider is ResizeImage ? provider.imageProvider : provider;
        if (inner is AssetImage) {
          expect(
            inner.assetName,
            isNot(contains('grain_tile')),
            reason: 'Viewport grain overlay image must not be rendered.',
          );
        }
      }
      _assertNoRawOpacity(tester, contextLabel: 'LandingPage');

      // Dismiss GDPR floating banner and verify it unmounts cleanly
      expect(find.byType(GdprFloatingBanner), findsOneWidget);
      await tester.tap(find.text('Got it'));
      await _pumpAndSettleFast(tester);
      expect(find.text('Got it'), findsNothing);

      // 2. Open AuthDialog and verify LandingPage does NOT rebuild underneath
      final rebuiltDuringOpen = await _captureRebuilds(tester, () async {
        await tester.tap(find.widgetWithText(ClayTextButton, 'Sign in').first);
      });
      await _pumpAndSettleFast(tester);
      expect(find.byType(AuthDialog), findsOneWidget);
      expect(
        rebuiltDuringOpen.contains(LandingPage),
        isFalse,
        reason: 'Opening AuthDialog must not rebuild LandingPage underneath.',
      );
      _assertNoRawOpacity(tester, contextLabel: 'AuthDialog');

      // Sign in with unverified account -> VerifyEmailScreen
      final authFields = find.descendant(
        of: find.byType(AuthDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(authFields.at(0), 'owner@example.com');
      await tester.enterText(authFields.at(1), 'secret123');
      await tester.tap(
        find.descendant(
          of: find.byType(AuthDialog),
          matching: find.widgetWithText(ClayButton, 'Sign in'),
        ),
      );
      await _pumpAndSettleFast(tester);

      expect(find.byType(VerifyEmailScreen), findsOneWidget);
      expect(find.text('Verify your email'), findsOneWidget);
      _assertNoRawOpacity(tester, contextLabel: 'VerifyEmailScreen');

      // Reload verified -> DashboardScreen
      await tester.tap(find.text("I've verified"));
      await _pumpAndSettleFast(tester);

      expect(find.byType(DashboardScreen), findsOneWidget);
      expect(find.text('ACTIVE QR LINKS'), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('20'), findsOneWidget); // total scans 14 + 6
      expect(find.text('FREE QUOTA'), findsOneWidget);
      expect(find.text('2 / 10'), findsOneWidget);
      expect(find.byType(QrLinkClayCard), findsNWidgets(2));
      expect(
        find.descendant(
          of: find.byType(QrLinkClayCard).first,
          matching: find.byType(RepaintBoundary),
        ),
        findsWidgets,
      );
      _assertNoRawOpacity(tester, contextLabel: 'DashboardScreen');

      // 3. Search filtering
      final searchField = find.byType(TextField).first;
      await tester.enterText(searchField, 'alpha');
      await tester.pump();
      expect(find.byType(QrLinkClayCard), findsOneWidget);
      expect(find.text('Alpha Launch'), findsOneWidget);
      expect(find.text('Beta Waitlist'), findsNothing);

      // Clear search
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      expect(find.byType(QrLinkClayCard), findsNWidgets(2));

      // Refresh cooldown toast on BOTH navbar and inline refresh buttons
      final navbarRefresh = find.byTooltip(RegExp('Refresh'));
      expect(navbarRefresh, findsOneWidget);
      await tester.tap(navbarRefresh);
      await _pumpAndSettleFast(tester);
      expect(find.textContaining('Wait '), findsOneWidget);
      final fetchesBeforeInline = qrRepo.fetchCount;

      // Dismiss existing toast and tap inline refresh button
      await tester.pump(const Duration(seconds: 4));
      await tester.tap(find.widgetWithText(ClayButton, 'Refresh stats'));
      await _pumpAndSettleFast(tester);
      expect(find.textContaining('Wait '), findsOneWidget);
      expect(qrRepo.fetchCount, equals(fetchesBeforeInline));

      // Advance clock past cooldown to verify refresh actually executes
      now = now.add(const Duration(seconds: 31));
      await tester.pump(const Duration(seconds: 4));
      await tester.tap(find.widgetWithText(ClayButton, 'Refresh stats'));
      await _pumpAndSettleFast(tester);
      expect(qrRepo.fetchCount, equals(fetchesBeforeInline + 1));

      // Create QR Link (including accurate 3-48 chars Slug guidance)
      await tester.tap(find.widgetWithText(ClayButton, 'New QR Link'));
      await _pumpAndSettleFast(tester);
      expect(find.byType(QrLinkFormDialog), findsOneWidget);
      expect(
        find.text('Lowercase a-z, 0-9, "-" or "_" (3-48 chars).'),
        findsOneWidget,
      );
      _assertNoRawOpacity(tester, contextLabel: 'QrLinkFormDialog (create)');

      final createFields = find.descendant(
        of: find.byType(QrLinkFormDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(createFields.at(0), 'gamma');
      await tester.enterText(createFields.at(1), 'Gamma Promo');
      await tester.enterText(createFields.at(2), 'https://gamma.example.com');
      await tester.tap(find.widgetWithText(ClayButton, 'Create QR Link'));
      await _pumpAndSettleFast(tester);

      expect(find.byType(QrLinkFormDialog), findsNothing);
      expect(find.text('Gamma Promo'), findsOneWidget);
      expect(find.text('3 / 10'), findsOneWidget);

      // Edit QR Link and verify disabled Slug field uses zero Opacity wrapper
      final gammaCard = find.widgetWithText(QrLinkClayCard, 'Gamma Promo');
      await tester.ensureVisible(gammaCard);
      await tester.tap(
        find.descendant(
          of: gammaCard,
          matching: find.widgetWithText(ClayButton, 'Edit'),
        ),
      );
      await _pumpAndSettleFast(tester);
      expect(find.byType(QrLinkFormDialog), findsOneWidget);
      _assertNoRawOpacity(tester, contextLabel: 'QrLinkFormDialog (edit)');

      final editFields = find.descendant(
        of: find.byType(QrLinkFormDialog),
        matching: find.byType(TextField),
      );
      final slugTextField = tester.widget<TextField>(editFields.at(0));
      expect(slugTextField.enabled, isFalse);
      expect(
        find.ancestor(
          of: editFields.at(0),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );

      await tester.enterText(editFields.at(1), 'Gamma Updated');
      await tester.tap(find.widgetWithText(ClayButton, 'Save changes'));
      await _pumpAndSettleFast(tester);
      expect(find.text('Gamma Updated'), findsOneWidget);

      // 4. Open QrStudioDialog: switch style/gradient/Center Icon, pick Local Logo, export PNG, save QR Style
      final updatedGammaCard =
          find.widgetWithText(QrLinkClayCard, 'Gamma Updated');
      await tester.ensureVisible(updatedGammaCard);
      await tester.tap(
        find.descendant(
          of: updatedGammaCard,
          matching: find.widgetWithText(ClayButton, 'QR Studio'),
        ),
      );
      await _pumpAndSettleFast(tester);
      expect(find.byType(QrStudioDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ClayDialog),
          matching: find.byType(RepaintBoundary),
        ),
        findsWidgets,
      );
      _assertNoRawOpacity(tester, contextLabel: 'QrStudioDialog');

      // Switch module style
      await tester.tap(find.text('Dots'));
      await tester.pump();

      // Switch to Gradient foreground mode
      await tester.tap(find.text('Linear gradient'));
      await tester.pump();
      expect(find.text('GRADIENT START'), findsOneWidget);

      // Pick a built-in Center Icon (uses first catalog icon label)
      final firstIcon = QrIconCatalog.all.first;
      final iconFinder = find.text(firstIcon.label);
      await tester.ensureVisible(iconFinder);
      await tester.tap(iconFinder);
      await tester.pump();
      expect(
        find.textContaining('Center Icon enabled'),
        findsOneWidget,
      );

      // Pick a Local Logo via fake picker service
      final logoBtn = find.widgetWithText(ClayButton, 'Add Local Logo');
      await tester.ensureVisible(logoBtn);
      await tester.tap(logoBtn);
      await _pumpAndSettleFast(tester);
      expect(find.textContaining('Local Logo (brand.png)'), findsOneWidget);

      // Export PNG via fake download service
      await tester.tap(find.widgetWithText(ClayButton, 'Download PNG (1024 px)'));
      await _pumpAndSettleFast(tester);
      expect(renderer.exportCalls, equals(1));
      expect(downloads.artifacts.last.fileName, contains('gamma'));
      expect(downloads.artifacts.last.mimeType, equals('image/png'));

      // Save QR Style and verify persistence in repository
      await tester.tap(find.widgetWithText(ClayButton, 'Save QR Style'));
      await _pumpAndSettleFast(tester);
      final savedGamma = qrRepo.links.firstWhere((l) => l.slug == 'gamma');
      expect(savedGamma.design.useGradient, isTrue);
      expect(savedGamma.design.style, equals(QrModuleStyle.dots));

      // Close QR Studio and verify saved QR Style persists on the card
      await tester.tap(find.widgetWithText(ClayTextButton, 'Close'));
      await _pumpAndSettleFast(tester);
      expect(find.byType(QrStudioDialog), findsNothing);
      final persistedCard = tester.widget<QrLinkClayCard>(
        find.widgetWithText(QrLinkClayCard, 'Gamma Updated'),
      );
      expect(persistedCard.link.design.useGradient, isTrue);
      expect(persistedCard.link.design.style, equals(QrModuleStyle.dots));

      // Delete QR Link
      final deleteCard = find.widgetWithText(QrLinkClayCard, 'Gamma Updated');
      await tester.ensureVisible(deleteCard);
      await tester.tap(
        find.descendant(
          of: deleteCard,
          matching: find.byTooltip('Delete QR Link'),
        ),
      );
      await _pumpAndSettleFast(tester);
      await tester.tap(find.widgetWithText(ClayButton, 'Delete QR Link'));
      await _pumpAndSettleFast(tester);
      expect(find.text('Gamma Updated'), findsNothing);
      expect(find.text('2 / 10'), findsOneWidget);

      // 5. Open Account & Privacy menu -> Account & Privacy dialog -> Export JSON -> Privacy & Cookies -> Erase account
      await tester.tap(find.byTooltip('owner@example.com'));
      await _pumpAndSettleFast(tester);
      expect(find.text('Account & Privacy'), findsOneWidget);
      _assertNoRawOpacity(tester, contextLabel: 'Account menu popover');

      await tester.tap(find.text('Account & Privacy'));
      await _pumpAndSettleFast(tester);
      expect(find.byType(AccountSettingsDialog), findsOneWidget);
      _assertNoRawOpacity(tester, contextLabel: 'AccountSettingsDialog');

      // Export JSON via fake download service
      await tester.tap(
        find.widgetWithText(ClayButton, 'Export data as JSON (Art. 20)'),
      );
      await _pumpAndSettleFast(tester);
      final jsonExport = downloads.artifacts.last;
      expect(jsonExport.fileName, equals('kursorqr-gdpr-export.json'));
      final decoded = jsonDecode(utf8.decode(jsonExport.bytes)) as Map<String, dynamic>;
      final account = decoded['account'] as Map<String, dynamic>;
      expect(account['email'], equals('owner@example.com'));
      expect((decoded['qrLinks'] as List<dynamic>).length, equals(2));

      // Open Privacy & Cookies dialog and verify it references Account & Privacy
      await tester.tap(
        find.descendant(
          of: find.byType(AccountSettingsDialog),
          matching: find.widgetWithText(ClayButton, 'Privacy & Cookies'),
        ),
      );
      await _pumpAndSettleFast(tester);
      expect(find.byType(GdprPolicyDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(GdprPolicyDialog),
          matching: find.textContaining('Account & Privacy'),
        ),
        findsWidgets,
      );
      _assertNoRawOpacity(tester, contextLabel: 'GdprPolicyDialog');

      final gdprCloseBtn = find.descendant(
        of: find.byType(GdprPolicyDialog),
        matching: find.widgetWithText(ClayButton, 'Close'),
      );
      await tester.ensureVisible(gdprCloseBtn);
      await tester.tap(gdprCloseBtn);
      await _pumpAndSettleFast(tester);

      // Erase account and verify return to LandingPage
      final deleteAccountBtn =
          find.widgetWithText(ClayButton, 'Delete account and all data');
      await tester.ensureVisible(deleteAccountBtn);
      await tester.tap(deleteAccountBtn);
      await _pumpAndSettleFast(tester);
      await tester.tap(find.widgetWithText(ClayButton, 'Erase everything'));
      await _pumpAndSettleFast(tester);

      expect(qrRepo.erasedOwners, contains('uid-integration'));
      expect(authRepo.accountDeleted, isTrue);
      expect(find.byType(LandingPage), findsOneWidget);
    },
  );

  testWidgets('Free Quota enforcement (10/10) disables New QR Link creation',
      (tester) async {
    _setDesktopViewport(tester);

    final authRepo = _InMemoryAuthRepository();
    final qrRepo = _InMemoryQrLinkRepository([
      for (var i = 1; i <= AppConfig.maxQrLinksPerAccount; i++)
        _makeLink(slug: 'link-$i', title: 'Link $i', ownerId: 'uid-google'),
    ]);
    addTearDown(authRepo.close);

    await tester.pumpWidget(
      KursorQrApp(
        authRepository: authRepo,
        qrLinkRepository: qrRepo,
        clipboardService: const _FakeClipboardService([]),
        fileDownloadService: _FakeFileDownloadService(),
        localImagePickerService: _FakeLocalImagePickerService(),
        qrRenderService: _FakeQrRenderService(),
      ),
    );
    authRepo.emit(
      const AuthUser(
        uid: 'uid-google',
        email: 'google@example.com',
        emailVerified: true,
      ),
    );
    await _pumpAndSettleFast(tester);

    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.text('10 / 10'), findsNWidgets(2));
    final limitBtn = find.widgetWithText(ClayButton, 'Free Quota (10/10)');
    expect(limitBtn, findsOneWidget);
    expect(tester.widget<ClayButton>(limitBtn).onPressed, isNull);
    _assertNoRawOpacity(tester, contextLabel: 'DashboardScreen at 10/10 quota');
  });
}
