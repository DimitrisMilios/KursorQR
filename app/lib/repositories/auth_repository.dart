import 'package:firebase_auth/firebase_auth.dart';

import '../models/auth_user.dart';

/// Repository encapsulating all Firebase Authentication operations.
/// Translates Firebase SDK types and exceptions into pure domain models.
class AuthRepository {
  AuthRepository({FirebaseAuth? firebaseAuth})
      : _auth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  /// Maps a [FirebaseAuthException] to a domain [AuthFailure].
  static AuthFailure translateException(FirebaseAuthException e) {
    if (e.code == 'requires-recent-login') {
      return AuthFailure(
        code: e.code,
        message:
            'For security, please sign out and sign back in right before deleting your account.',
      );
    }
    return AuthFailure(
      code: e.code,
      message: e.message ?? 'Authentication error (${e.code}).',
    );
  }

  static AuthUser? _toAuthUser(User? user) {
    if (user == null) return null;
    return AuthUser(
      uid: user.uid,
      email: user.email,
      emailVerified: user.emailVerified,
    );
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (e) {
      throw translateException(e);
    }
  }

  AuthUser? get currentUser => _toAuthUser(_auth.currentUser);

  Stream<AuthUser?> authStateChanges() =>
      _auth.authStateChanges().map(_toAuthUser);

  Future<AuthUser?> signInWithGoogle() {
    return _guard(() async {
      final provider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      final credential = await _auth.signInWithPopup(provider);
      return _toAuthUser(credential.user);
    });
  }

  Future<AuthUser?> signInWithEmail({
    required String email,
    required String password,
  }) {
    return _guard(() async {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return _toAuthUser(credential.user);
    });
  }

  /// Creates an Email/Password account and immediately dispatches an email
  /// verification link to prevent throwaway bot spam on the free Spark tier.
  Future<AuthUser?> signUpWithEmail({
    required String email,
    required String password,
  }) {
    return _guard(() async {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user != null && !user.emailVerified) {
        await user.sendEmailVerification();
      }
      return _toAuthUser(user);
    });
  }

  Future<void> sendEmailVerification() {
    return _guard(() async {
      final user = _auth.currentUser;
      if (user != null && !user.emailVerified) {
        await user.sendEmailVerification();
      }
    });
  }

  /// Reloads the Firebase Auth profile & refreshes the ID token so Firestore
  /// rules immediately see `email_verified == true`.
  Future<AuthUser?> reloadAndRefreshUser() {
    return _guard(() async {
      final user = _auth.currentUser;
      if (user == null) return null;
      await user.reload();
      final refreshed = _auth.currentUser;
      if (refreshed != null && refreshed.emailVerified) {
        await refreshed.getIdToken(true);
      }
      return _toAuthUser(refreshed);
    });
  }

  Future<void> sendPasswordResetEmail(String email) {
    return _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));
  }

  Future<void> signOut() => _guard(() => _auth.signOut());

  /// Deletes the Firebase Auth account (GDPR Art. 17 Right to Erasure).
  /// May throw [AuthFailure] with `requiresRecentLogin == true`.
  Future<void> deleteCurrentUserAccount() {
    return _guard(() async {
      final user = _auth.currentUser;
      if (user == null) return;
      await user.delete();
    });
  }
}
