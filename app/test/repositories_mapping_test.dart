import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kursorqr/core/app_config.dart';
import 'package:kursorqr/models/qr_design_config.dart';
import 'package:kursorqr/models/qr_link.dart';
import 'package:kursorqr/repositories/auth_repository.dart';
import 'package:kursorqr/repositories/qr_link_repository.dart';

void main() {
  group('AuthRepository.translateException', () {
    test('maps requires-recent-login to friendly guidance with flag', () {
      final failure = AuthRepository.translateException(
        FirebaseAuthException(
          code: 'requires-recent-login',
          message: 'Internal SDK text',
        ),
      );

      expect(failure.code, 'requires-recent-login');
      expect(failure.requiresRecentLogin, isTrue);
      expect(failure.message, contains('sign out and sign back in'));
    });

    test('preserves SDK message when present for standard codes', () {
      final failure = AuthRepository.translateException(
        FirebaseAuthException(
          code: 'wrong-password',
          message: 'The password is invalid.',
        ),
      );

      expect(failure.code, 'wrong-password');
      expect(failure.requiresRecentLogin, isFalse);
      expect(failure.message, 'The password is invalid.');
    });

    test('falls back to code-based message when SDK message is null', () {
      final failure = AuthRepository.translateException(
        FirebaseAuthException(code: 'network-request-failed'),
      );

      expect(failure.code, 'network-request-failed');
      expect(failure.message, 'Authentication error (network-request-failed).');
    });
  });

  group('QrLinkRepository.fromDocumentData', () {
    test('maps full Firestore fields including Timestamps and design', () {
      final created = DateTime(2026, 1, 10, 8, 30);
      final updated = DateTime(2026, 2, 15, 14, 45);
      const design = QrDesignConfig(
        useGradient: true,
        style: QrModuleStyle.dots,
        iconId: 'app_store',
      );

      final link = QrLinkRepository.fromDocumentData(
        slug: 'my-app',
        data: {
          'ownerId': 'uid-42',
          'title': '  Launch Campaign  ',
          'webUrl': 'https://example.com',
          'iosUrl': 'https://apps.apple.com/app/id123',
          'androidUrl': 'https://play.google.com/store/apps/details?id=com.a',
          'isActive': false,
          'totalScans': 120,
          'iosScans': 70,
          'androidScans': 50,
          'design': design.toMap(),
          'createdAt': Timestamp.fromDate(created),
          'updatedAt': Timestamp.fromDate(updated),
        },
      );

      expect(
        link,
        equals(
          QrLink(
            slug: 'my-app',
            ownerId: 'uid-42',
            title: 'Launch Campaign',
            webUrl: 'https://example.com',
            iosUrl: 'https://apps.apple.com/app/id123',
            androidUrl: 'https://play.google.com/store/apps/details?id=com.a',
            isActive: false,
            totalScans: 120,
            iosScans: 70,
            androidScans: 50,
            design: design,
            createdAt: created,
            updatedAt: updated,
          ),
        ),
      );
    });

    test('applies safe defaults when data is null or fields are blank', () {
      final link = QrLinkRepository.fromDocumentData(
        slug: 'fallback-slug',
        data: const {'title': '   '},
      );

      expect(link.slug, 'fallback-slug');
      expect(link.title, 'fallback-slug');
      expect(link.ownerId, '');
      expect(link.isActive, isTrue);
      expect(link.totalScans, 0);
      expect(link.iosScans, 0);
      expect(link.androidScans, 0);
      expect(link.design, const QrDesignConfig());
      expect(link.createdAt, isNull);
      expect(link.updatedAt, isNull);

      final empty = QrLinkRepository.fromDocumentData(
        slug: 'empty-doc',
        data: null,
      );
      expect(empty.title, 'empty-doc');
      expect(empty.isActive, isTrue);
    });
  });

  group('QrLink value semantics and export JSON', () {
    test('implements value equality and hashCode across all fields', () {
      final dt = DateTime.utc(2026, 3, 1);
      final a = QrLink(
        slug: 'demo',
        ownerId: 'u1',
        title: 'Demo',
        webUrl: 'https://example.com',
        iosUrl: '',
        androidUrl: '',
        isActive: true,
        totalScans: 5,
        iosScans: 3,
        androidScans: 2,
        design: const QrDesignConfig(style: QrModuleStyle.squares),
        createdAt: dt,
        updatedAt: dt,
      );
      final b = QrLink(
        slug: 'demo',
        ownerId: 'u1',
        title: 'Demo',
        webUrl: 'https://example.com',
        iosUrl: '',
        androidUrl: '',
        isActive: true,
        totalScans: 5,
        iosScans: 3,
        androidScans: 2,
        design: const QrDesignConfig(style: QrModuleStyle.squares),
        createdAt: dt,
        updatedAt: dt,
      );
      final diffTitle = a.copyWith(title: 'Other');
      final diffDesign = a.copyWith(
        design: const QrDesignConfig(style: QrModuleStyle.dots),
      );
      final diffScans = a.copyWith(totalScans: 6);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(diffTitle)));
      expect(a, isNot(equals(diffDesign)));
      expect(a, isNot(equals(diffScans)));
    });

    test('toExportJson includes redirectUrl, anonymous counters, design, and ISO dates', () {
      final created = DateTime.utc(2026, 1, 2, 3, 4, 5);
      final updated = DateTime.utc(2026, 1, 3, 4, 5, 6);
      const design = QrDesignConfig(iconId: 'web', style: QrModuleStyle.smooth);
      final link = QrLink(
        slug: 'summer',
        ownerId: 'owner-1',
        title: 'Summer Sale',
        webUrl: 'https://example.com/summer',
        iosUrl: 'https://apps.apple.com/app/id999',
        androidUrl: '',
        isActive: true,
        totalScans: 10,
        iosScans: 4,
        androidScans: 6,
        design: design,
        createdAt: created,
        updatedAt: updated,
      );

      final json = link.toExportJson();
      expect(json['slug'], 'summer');
      expect(json['redirectUrl'], '${AppConfig.redirectBaseUrl}/summer');
      expect(json['title'], 'Summer Sale');
      expect(json['webUrl'], 'https://example.com/summer');
      expect(json['iosUrl'], 'https://apps.apple.com/app/id999');
      expect(json['androidUrl'], '');
      expect(json['isActive'], isTrue);
      expect(json['anonymousScanCounters'], {
        'totalScans': 10,
        'iosScans': 4,
        'androidScans': 6,
      });
      expect(json['design'], design.toMap());
      expect(json['createdAt'], created.toIso8601String());
      expect(json['updatedAt'], updated.toIso8601String());
    });
  });
}
