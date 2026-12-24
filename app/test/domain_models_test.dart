import 'package:flutter_test/flutter_test.dart';
import 'package:kursorqr/models/auth_user.dart';

void main() {
  group('AuthUser', () {
    test('supports value equality and consistent hashCode', () {
      const a = AuthUser(
        uid: 'user-1',
        email: 'alice@example.com',
        emailVerified: true,
      );
      const b = AuthUser(
        uid: 'user-1',
        email: 'alice@example.com',
        emailVerified: true,
      );
      const c = AuthUser(
        uid: 'user-1',
        email: 'alice@example.com',
        emailVerified: false,
      );

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });

    test('defaults emailVerified to false and allows null email', () {
      const user = AuthUser(uid: 'anon-1');
      expect(user.email, isNull);
      expect(user.emailVerified, isFalse);
    });
  });

  group('AuthFailure', () {
    test('exposes code, message, and requiresRecentLogin flag', () {
      const recentLogin = AuthFailure(
        code: 'requires-recent-login',
        message: 'Please sign in again.',
      );
      const invalidCred = AuthFailure(
        code: 'invalid-credential',
        message: 'Wrong email or password.',
      );

      expect(recentLogin.requiresRecentLogin, isTrue);
      expect(invalidCred.requiresRecentLogin, isFalse);
      expect(recentLogin.toString(), 'Please sign in again.');
      expect(
        recentLogin,
        equals(
          const AuthFailure(
            code: 'requires-recent-login',
            message: 'Please sign in again.',
          ),
        ),
      );
    });
  });
}
