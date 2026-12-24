import 'package:flutter/foundation.dart';

/// Pure, immutable domain model for an authenticated account.
/// Keeps `firebase_auth` types confined to the repository layer.
@immutable
class AuthUser {
  const AuthUser({
    required this.uid,
    this.email,
    this.emailVerified = false,
  });

  final String uid;
  final String? email;
  final bool emailVerified;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AuthUser &&
            other.uid == uid &&
            other.email == email &&
            other.emailVerified == emailVerified);
  }

  @override
  int get hashCode => Object.hash(uid, email, emailVerified);

  @override
  String toString() =>
      'AuthUser(uid: $uid, email: $email, emailVerified: $emailVerified)';
}

/// Typed authentication failure emitted by `AuthRepository` so ViewModels
/// and Views never depend on `FirebaseAuthException`.
@immutable
class AuthFailure implements Exception {
  const AuthFailure({
    required this.code,
    required this.message,
  });

  final String code;
  final String message;

  bool get requiresRecentLogin => code == 'requires-recent-login';

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AuthFailure && other.code == code && other.message == message);
  }

  @override
  int get hashCode => Object.hash(code, message);

  @override
  String toString() => message;
}
