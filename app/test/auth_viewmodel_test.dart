import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kursorqr/models/auth_user.dart';
import 'package:kursorqr/models/qr_link.dart';
import 'package:kursorqr/repositories/auth_repository.dart';
import 'package:kursorqr/repositories/qr_link_repository.dart';
import 'package:kursorqr/viewmodels/auth_form_viewmodel.dart';
import 'package:kursorqr/viewmodels/auth_viewmodel.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AuthUser? initialUser, List<String>? callLog})
      : _currentUser = initialUser,
        callLog = callLog ?? [];

  final StreamController<AuthUser?> _authController =
      StreamController<AuthUser?>.broadcast();

  AuthUser? _currentUser;
  AuthFailure? nextFailure;
  Object? nextError;
  AuthUser? reloadResult;

  int signInWithGoogleCalls = 0;
  int signInWithEmailCalls = 0;
  int signUpWithEmailCalls = 0;
  int sendPasswordResetCalls = 0;
  int sendEmailVerificationCalls = 0;
  int reloadCalls = 0;
  int signOutCalls = 0;
  int deleteAccountCalls = 0;
  String? lastEmail;
  String? lastPassword;
  final List<String> callLog;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Stream<AuthUser?> authStateChanges() => _authController.stream;

  void emitUser(AuthUser? user) {
    _currentUser = user;
    _authController.add(user);
  }

  void _maybeThrow() {
    final failure = nextFailure;
    if (failure != null) {
      nextFailure = null;
      throw failure;
    }
    final err = nextError;
    if (err != null) {
      nextError = null;
      throw err;
    }
  }

  @override
  Future<AuthUser?> signInWithGoogle() async {
    signInWithGoogleCalls += 1;
    callLog.add('signInWithGoogle');
    _maybeThrow();
    return _currentUser;
  }

  @override
  Future<AuthUser?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    signInWithEmailCalls += 1;
    lastEmail = email;
    lastPassword = password;
    callLog.add('signInWithEmail');
    _maybeThrow();
    return _currentUser;
  }

  @override
  Future<AuthUser?> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    signUpWithEmailCalls += 1;
    lastEmail = email;
    lastPassword = password;
    callLog.add('signUpWithEmail');
    _maybeThrow();
    return _currentUser;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    sendPasswordResetCalls += 1;
    lastEmail = email;
    callLog.add('sendPasswordResetEmail');
    _maybeThrow();
  }

  @override
  Future<void> sendEmailVerification() async {
    sendEmailVerificationCalls += 1;
    callLog.add('sendEmailVerification');
    _maybeThrow();
  }

  @override
  Future<AuthUser?> reloadAndRefreshUser() async {
    reloadCalls += 1;
    callLog.add('reloadAndRefreshUser');
    _maybeThrow();
    _currentUser = reloadResult;
    return reloadResult;
  }

  @override
  Future<void> signOut() async {
    signOutCalls += 1;
    callLog.add('signOut');
    emitUser(null);
  }

  @override
  Future<void> deleteCurrentUserAccount() async {
    deleteAccountCalls += 1;
    callLog.add('deleteCurrentUserAccount');
    _maybeThrow();
    emitUser(null);
  }

  Future<void> dispose() => _authController.close();
}

class FakeQrLinkRepository implements QrLinkRepository {
  FakeQrLinkRepository({this.callLog});

  final List<String>? callLog;
  final List<String> deletedUserIds = [];
  Object? nextDeleteError;

  @override
  Future<List<QrLink>> fetchUserLinks(String ownerId) async => const [];

  @override
  Future<void> deleteAllUserData(String ownerId) async {
    callLog?.add('deleteAllUserData:$ownerId');
    final err = nextDeleteError;
    if (err != null) {
      nextDeleteError = null;
      throw err;
    }
    deletedUserIds.add(ownerId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late List<String> callLog;
  late FakeAuthRepository authRepo;
  late FakeQrLinkRepository qrRepo;
  late AuthViewModel vm;

  setUp(() {
    callLog = [];
    authRepo = FakeAuthRepository(callLog: callLog);
    qrRepo = FakeQrLinkRepository(callLog: callLog);
    vm = AuthViewModel(
      authRepository: authRepo,
      qrLinkRepository: qrRepo,
    );
  });

  tearDown(() async {
    vm.dispose();
    await authRepo.dispose();
  });

  group('AuthViewModel', () {
    test('starts initializing and updates state from authStateChanges stream',
        () async {
      expect(vm.isInitializing, isTrue);
      expect(vm.isSignedIn, isFalse);
      expect(vm.isEmailVerified, isFalse);

      var notifications = 0;
      vm.addListener(() => notifications += 1);

      const user = AuthUser(
        uid: 'u1',
        email: 'alex@example.com',
        emailVerified: true,
      );
      authRepo.emitUser(user);
      await pumpEventQueue();

      expect(vm.isInitializing, isFalse);
      expect(vm.user, user);
      expect(vm.isSignedIn, isTrue);
      expect(vm.isEmailVerified, isTrue);
      expect(notifications, 1);

      authRepo.emitUser(null);
      await pumpEventQueue();

      expect(vm.isSignedIn, isFalse);
      expect(vm.isEmailVerified, isFalse);
      expect(notifications, 2);
    });

    test('clearMessages is a no-op when both messages are already null', () {
      var notifications = 0;
      vm.addListener(() => notifications += 1);

      vm.clearMessages();

      expect(notifications, 0);
    });

    test('clearMessages clears active message and notifies once', () async {
      authRepo.nextFailure = const AuthFailure(
        code: 'invalid-credential',
        message: 'Wrong email or password.',
      );
      await vm.signInWithEmail(email: 'a@b.com', password: 'secret');
      expect(vm.errorMessage, 'Wrong email or password.');

      var notifications = 0;
      vm.addListener(() => notifications += 1);

      vm.clearMessages();
      expect(vm.errorMessage, isNull);
      expect(vm.infoMessage, isNull);
      expect(notifications, 1);

      // Calling a second time is a no-op.
      vm.clearMessages();
      expect(notifications, 1);
    });

    test('signInWithGoogle succeeds and toggles isBusy symmetrically', () async {
      final busyStates = <bool>[];
      vm.addListener(() => busyStates.add(vm.isBusy));

      final ok = await vm.signInWithGoogle();

      expect(ok, isTrue);
      expect(authRepo.signInWithGoogleCalls, 1);
      expect(busyStates, [true, false]);
      expect(vm.errorMessage, isNull);
    });

    test('signInWithEmail and signUpWithEmail delegate and surface AuthFailure',
        () async {
      expect(
        await vm.signInWithEmail(email: 'a@b.com', password: 'password1'),
        isTrue,
      );
      expect(authRepo.signInWithEmailCalls, 1);
      expect(authRepo.lastEmail, 'a@b.com');
      expect(authRepo.lastPassword, 'password1');

      authRepo.nextFailure = const AuthFailure(
        code: 'email-already-in-use',
        message: 'Email already registered.',
      );
      expect(
        await vm.signUpWithEmail(email: 'a@b.com', password: 'password1'),
        isFalse,
      );
      expect(authRepo.signUpWithEmailCalls, 1);
      expect(vm.errorMessage, 'Email already registered.');
      expect(vm.isBusy, isFalse);
    });

    test('sendPasswordReset sets trimmed infoMessage on success', () async {
      final ok = await vm.sendPasswordReset('  user@example.com  ');

      expect(ok, isTrue);
      expect(authRepo.sendPasswordResetCalls, 1);
      expect(vm.infoMessage, 'Password reset link sent to user@example.com.');
    });

    test('resendVerificationEmail sets infoMessage on success', () async {
      final ok = await vm.resendVerificationEmail();

      expect(ok, isTrue);
      expect(authRepo.sendEmailVerificationCalls, 1);
      expect(
        vm.infoMessage,
        'Verification email sent. Check your inbox and spam folder.',
      );
    });

    test('checkEmailVerificationStatus notifies when still unverified',
        () async {
      authRepo.reloadResult = const AuthUser(
        uid: 'u2',
        email: 'new@example.com',
        emailVerified: false,
      );

      final ok = await vm.checkEmailVerificationStatus();

      expect(ok, isTrue);
      expect(authRepo.reloadCalls, 1);
      expect(vm.isEmailVerified, isFalse);
      expect(
        vm.infoMessage,
        'Email not verified yet. Please click the link we sent to new@example.com.',
      );
    });

    test('checkEmailVerificationStatus clears infoMessage once verified',
        () async {
      authRepo.reloadResult = const AuthUser(
        uid: 'u2',
        email: 'new@example.com',
        emailVerified: true,
      );

      final ok = await vm.checkEmailVerificationStatus();

      expect(ok, isTrue);
      expect(vm.isEmailVerified, isTrue);
      expect(vm.infoMessage, isNull);
    });

    test('signOut clears messages and signs out via repository', () async {
      await vm.sendPasswordReset('user@example.com');
      expect(vm.infoMessage, isNotNull);

      await vm.signOut();

      expect(authRepo.signOutCalls, 1);
      expect(vm.errorMessage, isNull);
      expect(vm.infoMessage, isNull);
    });

    test('deleteAccountAndAllData returns false when signed out', () async {
      final ok = await vm.deleteAccountAndAllData();

      expect(ok, isFalse);
      expect(qrRepo.deletedUserIds, isEmpty);
      expect(authRepo.deleteAccountCalls, 0);
    });

    test('deleteAccountAndAllData wipes QR links before deleting auth account',
        () async {
      authRepo.emitUser(
        const AuthUser(
          uid: 'u99',
          email: 'erase@example.com',
          emailVerified: true,
        ),
      );
      await pumpEventQueue();
      authRepo.callLog.clear();
      callLog.clear();

      // Verify GDPR erasure wipes QR links before deleting auth account.
      final ok = await vm.deleteAccountAndAllData();

      expect(ok, isTrue);
      expect(qrRepo.deletedUserIds, ['u99']);
      expect(authRepo.deleteAccountCalls, 1);
      expect(callLog, ['deleteAllUserData:u99', 'deleteCurrentUserAccount']);
    });

    test('deleteAccountAndAllData surfaces requiresRecentLogin message',
        () async {
      authRepo.emitUser(
        const AuthUser(
          uid: 'u99',
          email: 'erase@example.com',
          emailVerified: true,
        ),
      );
      await pumpEventQueue();

      authRepo.nextFailure = const AuthFailure(
        code: 'requires-recent-login',
        message:
            'For security, please sign out and sign back in right before deleting your account.',
      );

      final ok = await vm.deleteAccountAndAllData();

      expect(ok, isFalse);
      expect(
        vm.errorMessage,
        contains('sign out and sign back in'),
      );
      expect(vm.isBusy, isFalse);
    });
  });

  group('AuthFormViewModel', () {
    test('constructor does not notify AuthViewModel or clear existing messages',
        () async {
      await vm.sendPasswordReset('keep@example.com');
      expect(vm.infoMessage, isNotNull);

      var parentNotifications = 0;
      vm.addListener(() => parentNotifications += 1);

      final formVm = AuthFormViewModel(authViewModel: vm);
      addTearDown(formVm.dispose);

      expect(parentNotifications, 0);
      expect(vm.infoMessage, isNotNull);
    });

    test('setSignUpMode toggles mode, clears field errors and parent messages',
        () async {
      final formVm = AuthFormViewModel(authViewModel: vm);
      addTearDown(formVm.dispose);

      await vm.sendPasswordReset('stale@example.com');
      expect(vm.infoMessage, isNotNull);

      await formVm.submitEmail();
      expect(formVm.emailError, isNotNull);
      expect(formVm.passwordError, isNotNull);

      var formNotifications = 0;
      formVm.addListener(() => formNotifications += 1);

      formVm.setSignUpMode(false); // no-op
      expect(formNotifications, 0);

      formVm.setSignUpMode(true);
      expect(formVm.isSignUp, isTrue);
      expect(formVm.emailError, isNull);
      expect(formVm.passwordError, isNull);
      expect(vm.infoMessage, isNull);
      expect(formNotifications, 1);
    });

    test('togglePasswordVisibility flips obscurePassword and notifies', () {
      final formVm = AuthFormViewModel(authViewModel: vm);
      addTearDown(formVm.dispose);

      expect(formVm.obscurePassword, isTrue);
      var notifications = 0;
      formVm.addListener(() => notifications += 1);

      formVm.togglePasswordVisibility();
      expect(formVm.obscurePassword, isFalse);
      expect(notifications, 1);

      formVm.togglePasswordVisibility();
      expect(formVm.obscurePassword, isTrue);
      expect(notifications, 2);
    });

    test('setEmail and setPassword clear errors only when present', () async {
      final formVm = AuthFormViewModel(authViewModel: vm);
      addTearDown(formVm.dispose);

      var notifications = 0;
      formVm.addListener(() => notifications += 1);

      formVm.setEmail('a@b.com');
      formVm.setPassword('123456');
      expect(notifications, 0);

      formVm.setEmail('bad');
      await formVm.submitEmail();
      expect(formVm.emailError, isNotNull);
      notifications = 0;

      formVm.setEmail('good@example.com');
      expect(formVm.emailError, isNull);
      expect(notifications, 1);
    });

    test('submitGoogle delegates to AuthViewModel', () async {
      final formVm = AuthFormViewModel(authViewModel: vm);
      addTearDown(formVm.dispose);

      expect(await formVm.submitGoogle(), isTrue);
      expect(authRepo.signInWithGoogleCalls, 1);
    });

    test('submitEmail validates before calling signIn or signUp', () async {
      final formVm = AuthFormViewModel(authViewModel: vm);
      addTearDown(formVm.dispose);

      formVm.setEmail('bad');
      formVm.setPassword('');
      expect(await formVm.submitEmail(), isFalse);
      expect(authRepo.signInWithEmailCalls, 0);
      expect(authRepo.signUpWithEmailCalls, 0);

      formVm.setEmail('user@example.com');
      formVm.setPassword('123456');
      expect(await formVm.submitEmail(), isTrue);
      expect(authRepo.signInWithEmailCalls, 1);

      formVm.setSignUpMode(true);
      formVm.setPassword('123');
      expect(await formVm.submitEmail(), isFalse);
      expect(formVm.passwordError, 'Password must be at least 6 characters');
      expect(authRepo.signUpWithEmailCalls, 0);

      formVm.setPassword('123456');
      expect(await formVm.submitEmail(), isTrue);
      expect(authRepo.signUpWithEmailCalls, 1);
    });

    test('sendPasswordReset validates email before delegating', () async {
      final formVm = AuthFormViewModel(authViewModel: vm);
      addTearDown(formVm.dispose);

      expect(await formVm.sendPasswordReset(), isFalse);
      expect(
        formVm.emailError,
        'Enter your email address first to reset your password',
      );
      expect(authRepo.sendPasswordResetCalls, 0);

      formVm.setEmail('reset@example.com');
      expect(await formVm.sendPasswordReset(), isTrue);
      expect(formVm.emailError, isNull);
      expect(authRepo.sendPasswordResetCalls, 1);
    });
  });
}
