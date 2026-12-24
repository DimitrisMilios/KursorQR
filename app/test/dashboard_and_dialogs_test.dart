import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kursorqr/models/auth_user.dart';
import 'package:kursorqr/models/qr_design_config.dart';
import 'package:kursorqr/models/qr_link.dart';
import 'package:kursorqr/repositories/auth_repository.dart';
import 'package:kursorqr/repositories/qr_link_repository.dart';
import 'package:kursorqr/services/clipboard_service.dart';
import 'package:kursorqr/services/file_download_service.dart';
import 'package:kursorqr/services/qr_render_service.dart';
import 'package:kursorqr/viewmodels/auth_viewmodel.dart';
import 'package:kursorqr/viewmodels/dashboard_viewmodel.dart';
import 'package:kursorqr/views/dashboard/dashboard_screen.dart';
import 'package:kursorqr/views/dashboard/qr_link_clay_card.dart';
import 'package:kursorqr/views/dialogs/account_settings_dialog.dart';
import 'package:kursorqr/views/dialogs/gdpr_policy_dialog.dart';
import 'package:kursorqr/views/dialogs/qr_link_form_dialog.dart';
import 'package:kursorqr/views/landing/landing_features_section.dart';
import 'package:kursorqr/views/landing/landing_footer.dart';
import 'package:kursorqr/views/landing/landing_hero_section.dart';
import 'package:kursorqr/views/landing/landing_navbar.dart';
import 'package:kursorqr/widgets/clay/clay.dart';
import 'package:provider/provider.dart';

class _FakeAuthRepository implements AuthRepository {
  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();
  AuthUser? _currentUser = const AuthUser(
    uid: 'uid-1',
    email: 'owner@example.com',
    emailVerified: true,
  );
  AuthFailure? nextFailure;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Stream<AuthUser?> authStateChanges() => _controller.stream;

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }

  @override
  Future<void> deleteCurrentUserAccount() async {
    final failure = nextFailure;
    if (failure != null) {
      nextFailure = null;
      throw failure;
    }
    _currentUser = null;
    _controller.add(null);
  }

  @override
  Future<void> sendEmailVerification() async {
    final failure = nextFailure;
    if (failure != null) {
      nextFailure = null;
      throw failure;
    }
  }

  Future<void> close() => _controller.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeQrLinkRepository implements QrLinkRepository {
  _FakeQrLinkRepository([List<QrLink> initial = const []])
      : storedLinks = List<QrLink>.from(initial);

  List<QrLink> storedLinks;
  int fetchCalls = 0;
  Object? nextFetchError;
  Completer<void>? pendingFetch;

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
  Future<void> deleteAllUserData(String ownerId) async {
    storedLinks = [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

QrLink _link(String slug, String title) => QrLink(
      slug: slug,
      ownerId: 'uid-1',
      title: title,
      webUrl: 'https://example.com/$slug',
      iosUrl: '',
      androidUrl: '',
      isActive: true,
      totalScans: 5,
      iosScans: 2,
      androidScans: 3,
    );

Future<List<Element>> _trackRebuilds(Future<void> Function() action) async {
  final prev = debugOnRebuildDirtyWidget;
  final rebuilt = <Element>[];
  debugOnRebuildDirtyWidget = (element, builtOnce) {
    rebuilt.add(element);
    prev?.call(element, builtOnce);
  };
  try {
    await action();
  } finally {
    debugOnRebuildDirtyWidget = prev;
  }
  return rebuilt;
}

Future<void> _setDesktopViewport(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _wrapDashboard({
  required AuthViewModel authVm,
  required DashboardViewModel dashVm,
}) {
  return MultiProvider(
    providers: [
      Provider<QrRenderService>.value(value: QrRenderService()),
      ChangeNotifierProvider<AuthViewModel>.value(value: authVm),
      ChangeNotifierProvider<DashboardViewModel>.value(value: dashVm),
    ],
    child: const MaterialApp(
      home: ClayMotionScope(
        motion: ClayMotion(enabled: false),
        child: DashboardScreen(),
      ),
    ),
  );
}

void main() {
  testWidgets(
      'DashboardScreen isolates rebuilds on manual refresh and search typing, and both refresh buttons show cooldown toast',
      (tester) async {
    await _setDesktopViewport(tester);
    var now = DateTime(2026, 12, 24, 12, 0, 0);
    final authRepo = _FakeAuthRepository();
    final qrRepo = _FakeQrLinkRepository([
      _link('alpha', 'Alpha Launch'),
      _link('beta', 'Beta Menu'),
    ]);
    final authVm = AuthViewModel(
      authRepository: authRepo,
      qrLinkRepository: qrRepo,
    );
    final dashVm = DashboardViewModel(
      repository: qrRepo,
      clipboardService: const ClipboardService(),
      fileDownloadService: const FileDownloadService(),
      ownerId: 'uid-1',
      ownerEmail: 'owner@example.com',
      clock: () => now,
    );
    addTearDown(() async {
      dashVm.dispose();
      authVm.dispose();
      await authRepo.close();
    });

    await tester.pumpWidget(_wrapDashboard(authVm: authVm, dashVm: dashVm));
    await tester.pumpAndSettle();

    expect(find.text('My QR Links'), findsOneWidget);
    expect(find.text('ACTIVE QR LINKS'), findsOneWidget);
    expect(find.text('Alpha Launch'), findsOneWidget);
    expect(find.text('Beta Menu'), findsOneWidget);

    // 1. Typing in search filters links and does NOT rebuild inline Refresh button.
    final searchRebuilds = await _trackRebuilds(() async {
      await tester.enterText(find.byType(TextField), 'alpha');
      await tester.pumpAndSettle();
    });
    expect(find.text('Alpha Launch'), findsOneWidget);
    expect(find.text('Beta Menu'), findsNothing);
    expect(
      searchRebuilds.where(
        (e) =>
            e.widget is ClayButton &&
            (e.widget as ClayButton).label == 'Refresh stats',
      ),
      isEmpty,
      reason: 'Typing in search must not rebuild the inline Refresh stats button.',
    );

    // 2. Both navbar refresh and inline 'Refresh stats' show cooldown toast.
    await tester.tap(find.text('Refresh stats'));
    await tester.pumpAndSettle();
    expect(
      find.text('Stats updated recently. Wait 15s before refreshing again.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Stats updated recently. Wait 15s before refreshing again.'));
    await tester.pumpAndSettle();

    now = now.add(const Duration(seconds: 5));
    await tester.tap(find.byIcon(Icons.refresh_rounded).first);
    await tester.pumpAndSettle();
    expect(
      find.text('Stats updated recently. Wait 10s before refreshing again.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Stats updated recently. Wait 10s before refreshing again.'));
    await tester.pumpAndSettle();

    // 3. Manual refresh (isLoading false -> true -> false) does NOT rebuild
    // the QR Link list or the search field when links are unchanged/failing.
    now = now.add(const Duration(seconds: 15));
    final pending = Completer<void>();
    qrRepo.pendingFetch = pending;
    qrRepo.nextFetchError = 'temp failure';

    final startRefreshRebuilds = await _trackRebuilds(() async {
      await tester.tap(find.text('Refresh stats'));
      await tester.pump();
    });
    expect(dashVm.isLoading, isTrue);
    expect(
      startRefreshRebuilds.where((e) => e.widget is QrLinkClayCard),
      isEmpty,
      reason: 'Starting manual refresh must not rebuild QR Link cards.',
    );
    expect(
      startRefreshRebuilds.where((e) => e.widget is ClayField),
      isEmpty,
      reason: 'Starting manual refresh must not rebuild the search field.',
    );

    final endRefreshRebuilds = await _trackRebuilds(() async {
      pending.complete();
      await tester.pumpAndSettle();
    });
    expect(dashVm.isLoading, isFalse);
    expect(
      endRefreshRebuilds.where((e) => e.widget is QrLinkClayCard),
      isEmpty,
      reason: 'Finishing a failed manual refresh must not rebuild QR Link cards.',
    );
    expect(
      endRefreshRebuilds.where((e) => e.widget is ClayField),
      isEmpty,
      reason: 'Finishing manual refresh must not rebuild the search field.',
    );
  });

  testWidgets(
      'DashboardNavbar opens Account & Privacy (StatelessWidget) and QrLinkFormDialog via Provider',
      (tester) async {
    await _setDesktopViewport(tester);
    final authRepo = _FakeAuthRepository();
    final qrRepo = _FakeQrLinkRepository([_link('one', 'One Link')]);
    final authVm = AuthViewModel(
      authRepository: authRepo,
      qrLinkRepository: qrRepo,
    );
    final dashVm = DashboardViewModel(
      repository: qrRepo,
      clipboardService: const ClipboardService(),
      fileDownloadService: const FileDownloadService(),
      ownerId: 'uid-1',
      ownerEmail: 'owner@example.com',
    );
    addTearDown(() async {
      dashVm.dispose();
      authVm.dispose();
      await authRepo.close();
    });

    await tester.pumpWidget(_wrapDashboard(authVm: authVm, dashVm: dashVm));
    await tester.pumpAndSettle();

    // Open avatar menu -> unified glossary labels.
    await tester.tap(find.text('O'));
    await tester.pumpAndSettle();
    expect(find.text('Account & Privacy'), findsOneWidget);
    expect(find.text('Privacy & Cookies'), findsOneWidget);
    expect(find.text('Account & GDPR'), findsNothing);
    expect(find.text('Privacy & cookies'), findsNothing);

    await tester.tap(find.text('Account & Privacy'));
    await tester.pumpAndSettle();

    final accountWidget = tester.widget<AccountSettingsDialog>(
      find.byType(AccountSettingsDialog),
    );
    expect(accountWidget, isA<StatelessWidget>());
    expect(find.text('Account & Privacy'), findsOneWidget);
    expect(find.text('Free Quota 1 / 10'), findsOneWidget);
    expect(find.text('Privacy & Cookies'), findsOneWidget);

    // Narrow Selector rebuild: auth error updates error alert without rebuilding dialog chrome or email.
    authRepo.nextFailure = const AuthFailure(
      code: 'requires-recent-login',
      message: 'Please sign in again.',
    );
    final authRebuilds = await _trackRebuilds(() async {
      await authVm.deleteAccountAndAllData();
      await tester.pumpAndSettle();
    });
    expect(find.text('Please sign in again.'), findsOneWidget);
    expect(
      authRebuilds.where(
        (e) =>
            e.widget is ClayDialog ||
            (e.widget is Text && (e.widget as Text).data == 'owner@example.com'),
      ),
      isEmpty,
    );

    // Close Account & Privacy and open New QR Link form dialog.
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('New QR Link'));
    await tester.pumpAndSettle();
    expect(find.byType(QrLinkFormDialog), findsOneWidget);
    expect(
      find.text('Lowercase a-z, 0-9, "-" or "_" (3-48 chars).'),
      findsOneWidget,
    );
    expect(find.textContaining('1-64 chars'), findsNothing);

    // Toggling Active must NOT rebuild ClayDialog or Slug field.
    final toggleRebuilds = await _trackRebuilds(() async {
      await tester.tap(find.byType(ClayToggle));
      await tester.pumpAndSettle();
    });
    expect(
      toggleRebuilds.where(
        (e) =>
            e.widget is ClayDialog ||
            (e.widget is ClayField && (e.widget as ClayField).label == 'Slug'),
      ),
      isEmpty,
    );
  });

  testWidgets('Privacy & Cookies and landing copy match GLOSSARY.md',
      (tester) async {
    await _setDesktopViewport(tester);

    await tester.pumpWidget(
      MaterialApp(
        home: ClayMotionScope(
          motion: const ClayMotion(enabled: false),
          child: const GdprPolicyDialog(),
        ),
      ),
    );
    expect(find.text('Privacy & Cookies'), findsOneWidget);
    expect(find.textContaining('Account & Privacy.'), findsNWidgets(2));
    expect(find.textContaining('Account & Privacy Settings'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        home: ClayMotionScope(
          motion: const ClayMotion(enabled: false),
          child: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  LandingNavbar(
                    onOpenPrivacy: () {},
                    onSignIn: () {},
                    onStartFree: () {},
                  ),
                  LandingHeroSection(
                    onCreateAccount: () {},
                    onTrySandbox: () {},
                  ),
                  const LandingFeaturesSection(),
                  LandingFooter(onOpenPrivacy: () {}),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Privacy & Cookies'), findsNWidgets(2));
    expect(find.text('Privacy & cookie policy'), findsNothing);
    expect(find.text('Try Instant QR Studio'), findsOneWidget);
    expect(find.textContaining('10 QR Links'), findsOneWidget);
  });
}
