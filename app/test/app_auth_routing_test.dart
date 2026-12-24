import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kursorqr/app.dart';
import 'package:kursorqr/models/auth_user.dart';
import 'package:kursorqr/models/qr_link.dart';
import 'package:kursorqr/repositories/auth_repository.dart';
import 'package:kursorqr/repositories/qr_link_repository.dart';
import 'package:kursorqr/services/clipboard_service.dart';
import 'package:kursorqr/services/file_download_service.dart';
import 'package:kursorqr/services/local_image_picker_service.dart';
import 'package:kursorqr/services/qr_render_service.dart';
import 'package:kursorqr/viewmodels/auth_viewmodel.dart';
import 'package:kursorqr/viewmodels/dashboard_viewmodel.dart';
import 'package:kursorqr/views/dashboard/dashboard_screen.dart';
import 'package:kursorqr/views/dialogs/auth_dialog.dart';
import 'package:kursorqr/views/landing/landing_hero_section.dart';
import 'package:kursorqr/views/landing/landing_page.dart';
import 'package:kursorqr/views/verify_email_screen.dart';
import 'package:kursorqr/widgets/clay/clay.dart';
import 'package:provider/provider.dart';

class _FakeAuthRepository implements AuthRepository {
  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();
  AuthUser? _currentUser;
  AuthFailure? nextFailure;
  Completer<void>? pendingAction;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Stream<AuthUser?> authStateChanges() => _controller.stream;

  void emitUser(AuthUser? user) {
    _currentUser = user;
    _controller.add(user);
  }

  Future<void> _awaitPendingOrFail() async {
    final completer = pendingAction;
    if (completer != null) {
      pendingAction = null;
      await completer.future;
    }
    final failure = nextFailure;
    if (failure != null) {
      nextFailure = null;
      throw failure;
    }
  }

  @override
  Future<AuthUser?> signInWithGoogle() async {
    await _awaitPendingOrFail();
    return _currentUser;
  }

  @override
  Future<AuthUser?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await _awaitPendingOrFail();
    return _currentUser;
  }

  @override
  Future<AuthUser?> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    await _awaitPendingOrFail();
    return _currentUser;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) => _awaitPendingOrFail();

  @override
  Future<void> sendEmailVerification() => _awaitPendingOrFail();

  @override
  Future<AuthUser?> reloadAndRefreshUser() async {
    await _awaitPendingOrFail();
    return _currentUser;
  }

  @override
  Future<void> signOut() async => emitUser(null);

  @override
  Future<void> deleteCurrentUserAccount() async => emitUser(null);

  Future<void> dispose() => _controller.close();
}

class _FakeQrLinkRepository implements QrLinkRepository {
  final List<String> fetchedOwners = [];

  @override
  Future<List<QrLink>> fetchUserLinks(String ownerId) async {
    fetchedOwners.add(ownerId);
    return [
      QrLink(
        slug: 'link-$ownerId',
        ownerId: ownerId,
        title: 'Link for $ownerId',
        webUrl: 'https://example.com/$ownerId',
        iosUrl: '',
        androidUrl: '',
        isActive: true,
        totalScans: 0,
        iosScans: 0,
        androidScans: 0,
      ),
    ];
  }

  @override
  Future<void> deleteAllUserData(String ownerId) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<void> setDesktopViewport(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget buildTestApp({
    required _FakeAuthRepository authRepo,
    required _FakeQrLinkRepository qrRepo,
  }) {
    return MediaQuery(
      data: const MediaQueryData(
        size: Size(1440, 1000),
        disableAnimations: true,
      ),
      child: KursorQrApp(
        authRepository: authRepo,
        qrLinkRepository: qrRepo,
        qrRenderService: QrRenderService(),
        clipboardService: const ClipboardService(),
        fileDownloadService: const FileDownloadService(),
        localImagePickerService: const LocalImagePickerService(),
        clock: () => DateTime(2026, 12, 24, 12, 0, 0),
      ),
    );
  }

  List<Element> trackRebuildsDuring(void Function() action) {
    final prev = debugOnRebuildDirtyWidget;
    final rebuilt = <Element>[];
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      rebuilt.add(element);
      prev?.call(element, builtOnce);
    };
    try {
      action();
    } finally {
      debugOnRebuildDirtyWidget = prev;
    }
    return rebuilt;
  }

  Future<List<Element>> trackRebuildsAsync(
    Future<void> Function() action,
  ) async {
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

  testWidgets(
      'KursorQrApp routes initializing -> Landing -> VerifyEmail -> Dashboard -> switch uid -> Landing without Firebase',
      (WidgetTester tester) async {
    await setDesktopViewport(tester);
    final authRepo = _FakeAuthRepository();
    final qrRepo = _FakeQrLinkRepository();
    addTearDown(authRepo.dispose);

    await tester.pumpWidget(buildTestApp(authRepo: authRepo, qrRepo: qrRepo));

    // Initializing spinner before first auth stream event.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(LandingPage), findsNothing);

    // Signed out -> LandingPage.
    authRepo.emitUser(null);
    await tester.pumpAndSettle();
    expect(find.byType(LandingPage), findsOneWidget);

    // Unverified user -> VerifyEmailScreen.
    authRepo.emitUser(
      const AuthUser(
        uid: 'u1',
        email: 'unverified@example.com',
        emailVerified: false,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(VerifyEmailScreen), findsOneWidget);
    expect(find.textContaining('unverified@example.com'), findsOneWidget);
    expect(find.text('Privacy & Cookies'), findsOneWidget);
    expect(find.text('Privacy & cookies'), findsNothing);

    // Verified user u1 -> DashboardScreen fetching u1's links.
    authRepo.emitUser(
      const AuthUser(
        uid: 'u1',
        email: 'alice@example.com',
        emailVerified: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(qrRepo.fetchedOwners, ['u1']);
    expect(find.text('Link for u1'), findsOneWidget);

    // Switching directly to verified user u2 recreates DashboardViewModel cleanly.
    authRepo.emitUser(
      const AuthUser(
        uid: 'u2',
        email: 'bob@example.com',
        emailVerified: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(qrRepo.fetchedOwners, ['u1', 'u2']);
    expect(find.text('Link for u2'), findsOneWidget);

    // Sign out -> back to LandingPage.
    authRepo.emitUser(null);
    await tester.pumpAndSettle();
    expect(find.byType(LandingPage), findsOneWidget);
    expect(find.byType(DashboardScreen), findsNothing);
  });

  testWidgets(
      'Opening AuthDialog, toggling mode, and AuthViewModel message/busy updates do not rebuild LandingPage',
      (WidgetTester tester) async {
    await setDesktopViewport(tester);
    final authRepo = _FakeAuthRepository();
    final qrRepo = _FakeQrLinkRepository();
    addTearDown(authRepo.dispose);

    await tester.pumpWidget(buildTestApp(authRepo: authRepo, qrRepo: qrRepo));
    authRepo.emitUser(null);
    await tester.pumpAndSettle();
    expect(find.byType(LandingPage), findsOneWidget);

    final authVm =
        tester.element(find.byType(LandingPage)).read<AuthViewModel>();
    var authNotifications = 0;
    authVm.addListener(() => authNotifications += 1);

    // Opening Sign In must not notify AuthViewModel or rebuild LandingPage.
    final openRebuilds = await trackRebuildsAsync(() async {
      await tester.tap(find.text('Sign in').first);
      await tester.pumpAndSettle();
    });
    expect(find.byType(AuthDialog), findsOneWidget);
    expect(authNotifications, 0);
    expect(
      openRebuilds.where((e) => e.widget is LandingPage || e.widget is LandingHeroSection),
      isEmpty,
    );

    // Switching Sign in -> Create account must not rebuild LandingPage.
    final toggleRebuilds = await trackRebuildsAsync(() async {
      await tester.tap(find.text('Create account').last);
      await tester.pumpAndSettle();
    });
    expect(find.text('Create free account'), findsWidgets);
    expect(
      toggleRebuilds.where((e) => e.widget is LandingPage || e.widget is LandingHeroSection),
      isEmpty,
    );

    // Emitting busy + error on AuthViewModel must not rebuild LandingPage.
    final completer = Completer<void>();
    authRepo.pendingAction = completer;
    authRepo.nextFailure = const AuthFailure(
      code: 'wrong-password',
      message: 'Incorrect credentials.',
    );

    final busyRebuilds = await trackRebuildsAsync(() async {
      unawaited(authVm.signInWithEmail(email: 'a@b.com', password: 'wrong'));
      await tester.pump();
    });
    expect(
      busyRebuilds.where((e) => e.widget is LandingPage || e.widget is LandingHeroSection),
      isEmpty,
    );

    final errorRebuilds = await trackRebuildsAsync(() async {
      completer.complete();
      await tester.pumpAndSettle();
    });
    expect(find.text('Incorrect credentials.'), findsOneWidget);
    expect(
      errorRebuilds.where((e) => e.widget is LandingPage || e.widget is LandingHeroSection),
      isEmpty,
    );

    // Clearing messages must not rebuild LandingPage.
    final clearRebuilds = trackRebuildsDuring(() {
      authVm.clearMessages();
    });
    await tester.pumpAndSettle();
    expect(find.text('Incorrect credentials.'), findsNothing);
    expect(
      clearRebuilds.where((e) => e.widget is LandingPage || e.widget is LandingHeroSection),
      isEmpty,
    );
  });

  testWidgets(
      'AuthDialog uses canonical Privacy & Cookies label and scopes password visibility rebuilds',
      (WidgetTester tester) async {
    await setDesktopViewport(tester);
    final authRepo = _FakeAuthRepository();
    final qrRepo = _FakeQrLinkRepository();
    addTearDown(authRepo.dispose);

    await tester.pumpWidget(buildTestApp(authRepo: authRepo, qrRepo: qrRepo));
    authRepo.emitUser(null);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign in').first);
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(AuthDialog),
        matching: find.text('Privacy & Cookies'),
      ),
      findsOneWidget,
    );
    expect(find.text('GDPR privacy & cookie disclosure'), findsNothing);

    TextField passwordField() => tester
        .widgetList<TextField>(find.byType(TextField))
        .firstWhere((tf) => tf.decoration?.hintText == 'Your password');
    expect(passwordField().obscureText, isTrue);

    // Toggle password visibility and confirm unrelated dialog controls did not rebuild.
    final rebuilt = await trackRebuildsAsync(() async {
      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pumpAndSettle();
    });
    expect(passwordField().obscureText, isFalse);
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    expect(rebuilt.where((e) => e.widget is ClayDialog), isEmpty);
    expect(
      rebuilt.where(
        (e) =>
            e.widget is ClayField &&
            (e.widget as ClayField).label == 'Email',
      ),
      isEmpty,
    );
    expect(
      rebuilt.where(
        (e) =>
            e.widget is ClayButton &&
            (e.widget as ClayButton).label == 'Continue with Google',
      ),
      isEmpty,
    );

    // Validate email & password field errors appear cleanly.
    await tester.tap(find.widgetWithText(ClayButton, 'Sign in').last);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);

    // Switching mode clears field errors and shows sign-up copy.
    await tester.tap(find.text('Create account').last);
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsNothing);
    expect(find.text('Enter your password'), findsNothing);
    expect(
      find.textContaining('verification link to prevent bot abuse'),
      findsOneWidget,
    );
  });

  testWidgets(
      'VerifyEmailScreen scopes updates with narrow Selectors without rebuilding static chrome',
      (WidgetTester tester) async {
    await setDesktopViewport(tester);
    final authRepo = _FakeAuthRepository();
    final qrRepo = _FakeQrLinkRepository();
    addTearDown(authRepo.dispose);

    await tester.pumpWidget(buildTestApp(authRepo: authRepo, qrRepo: qrRepo));
    authRepo.emitUser(
      const AuthUser(
        uid: 'u5',
        email: 'check@example.com',
        emailVerified: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Verify your email'), findsOneWidget);
    expect(find.text('Privacy & Cookies'), findsOneWidget);
    expect(find.text('Privacy & cookies'), findsNothing);

    final authVm =
        tester.element(find.byType(VerifyEmailScreen)).read<AuthViewModel>();
    authRepo.nextFailure = const AuthFailure(
      code: 'too-many-requests',
      message: 'Please wait before resending.',
    );

    final rebuilt = await trackRebuildsAsync(() async {
      await authVm.resendVerificationEmail();
      await tester.pumpAndSettle();
    });

    expect(find.text('Please wait before resending.'), findsOneWidget);
    expect(
      rebuilt.where(
        (e) =>
            e.widget is VerifyEmailScreen ||
            (e.widget is Text &&
                (e.widget as Text).data == 'Verify your email'),
      ),
      isEmpty,
    );
  });

  testWidgets(
      'Email-only update on the same verified uid does not rebuild _AuthRouteGate or DashboardScreen',
      (WidgetTester tester) async {
    await setDesktopViewport(tester);
    final authRepo = _FakeAuthRepository();
    final qrRepo = _FakeQrLinkRepository();
    addTearDown(authRepo.dispose);

    await tester.pumpWidget(buildTestApp(authRepo: authRepo, qrRepo: qrRepo));
    authRepo.emitUser(
      const AuthUser(
        uid: 'u1',
        email: 'alice@example.com',
        emailVerified: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(qrRepo.fetchedOwners, ['u1']);

    final rebuilt = await trackRebuildsAsync(() async {
      authRepo.emitUser(
        const AuthUser(
          uid: 'u1',
          email: 'alice.updated@example.com',
          emailVerified: true,
        ),
      );
      await tester.pumpAndSettle();
    });

    expect(
      rebuilt.where(
        (e) =>
            e.widget is ChangeNotifierProvider<DashboardViewModel> ||
            e.widget is DashboardScreen,
      ),
      isEmpty,
    );
    expect(qrRepo.fetchedOwners, ['u1']);
  });
}
