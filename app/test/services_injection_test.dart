import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kursorqr/core/app_config.dart';
import 'package:kursorqr/models/auth_user.dart';
import 'package:kursorqr/models/qr_design_config.dart';
import 'package:kursorqr/models/qr_link.dart';
import 'package:kursorqr/repositories/auth_repository.dart';
import 'package:kursorqr/repositories/qr_link_repository.dart';
import 'package:kursorqr/services/file_download_service.dart';
import 'package:kursorqr/services/local_image_picker_service.dart';
import 'package:kursorqr/services/qr_render_service.dart';
import 'package:kursorqr/viewmodels/auth_viewmodel.dart';
import 'package:kursorqr/viewmodels/dashboard_viewmodel.dart';
import 'package:kursorqr/viewmodels/qr_studio_viewmodel.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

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

class _FakeLocalImagePickerService extends LocalImagePickerService {
  PickedLocalImage? nextImage;
  Object? nextError;
  int? lastMaxBytes;

  @override
  Future<PickedLocalImage?> pickLocalLogoImage({required int maxBytes}) async {
    lastMaxBytes = maxBytes;
    final error = nextError;
    if (error != null) throw error;
    return nextImage;
  }
}

class _FakeQrRenderService extends QrRenderService {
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
    return Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]);
  }
}

class _FakeQrLinkRepository implements QrLinkRepository {
  _FakeQrLinkRepository(this._links);

  final List<QrLink> _links;
  final List<String> deletedAccounts = [];

  @override
  Future<List<QrLink>> fetchUserLinks(String ownerId) async => _links;

  @override
  Future<void> deleteAllUserData(String ownerId) async {
    deletedAccounts.add(ownerId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({AuthUser? initialUser}) : _currentUser = initialUser;

  AuthUser? _currentUser;
  AuthFailure? nextFailure;
  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Stream<AuthUser?> authStateChanges() => _controller.stream;

  @override
  Future<AuthUser?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (nextFailure != null) throw nextFailure!;
    _currentUser = AuthUser(uid: 'u1', email: email, emailVerified: true);
    _controller.add(_currentUser);
    return _currentUser;
  }

  @override
  Future<void> deleteCurrentUserAccount() async {
    if (nextFailure != null) throw nextFailure!;
    _currentUser = null;
    _controller.add(null);
  }

  Future<void> close() => _controller.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('DashboardViewModel with injected FileDownloadService', () {
    test('exportMyDataAsJson delegates JSON payload to FileDownloadService',
        () async {
      final downloadService = _FakeFileDownloadService();
      final link = QrLink(
        slug: 'launch',
        ownerId: 'uid-1',
        title: 'Launch',
        webUrl: 'https://example.com',
        iosUrl: '',
        androidUrl: '',
        isActive: true,
        totalScans: 42,
        iosScans: 20,
        androidScans: 22,
      );
      final vm = DashboardViewModel(
        repository: _FakeQrLinkRepository([link]),
        fileDownloadService: downloadService,
        ownerId: 'uid-1',
        ownerEmail: 'owner@example.com',
      );
      addTearDown(vm.dispose);

      await vm.refresh();
      vm.exportMyDataAsJson();

      expect(downloadService.downloads, hasLength(1));
      final file = downloadService.downloads.single;
      expect(file.fileName, 'kursorqr-gdpr-export.json');
      expect(file.mimeType, 'application/json;charset=utf-8');

      final decoded = jsonDecode(utf8.decode(file.bytes)) as Map<String, dynamic>;
      final account = decoded['account'] as Map<String, dynamic>;
      expect(account['uid'], 'uid-1');
      expect(account['email'], 'owner@example.com');
      expect(account['quotaUsed'], 1);
      expect(account['quotaLimit'], AppConfig.maxQrLinksPerAccount);

      final qrLinks = decoded['qrLinks'] as List<dynamic>;
      expect(qrLinks, hasLength(1));
      expect((qrLinks.single as Map<String, dynamic>)['slug'], 'launch');
    });
  });

  group('QrStudioViewModel with injected browser services', () {
    test('pickCustomLogo uses LocalImagePickerService and clears built-in icon',
        () async {
      final picker = _FakeLocalImagePickerService()
        ..nextImage = PickedLocalImage(
          bytes: Uint8List.fromList([1, 2, 3, 4]),
          fileName: 'logo.png',
        );
      final vm = QrStudioViewModel(
        renderService: _FakeQrRenderService(),
        localImagePickerService: picker,
        fileDownloadService: _FakeFileDownloadService(),
        data: 'https://kursorqr.web.app/r/demo',
        initialDesign: const QrDesignConfig(
          iconId: 'web',
          errorLevel: QrErrorCorrectLevel.M,
        ),
      );
      addTearDown(vm.dispose);

      await vm.pickCustomLogo();

      expect(picker.lastMaxBytes, AppConfig.maxLocalLogoBytes);
      expect(vm.hasCustomLogo, isTrue);
      expect(vm.customLogoName, 'logo.png');
      expect(vm.design.iconId, isEmpty);
      expect(vm.effectiveErrorLevel, QrErrorCorrectLevel.H);
      expect(vm.statusError, isNull);
    });

    test('pickCustomLogo leaves existing state unchanged on cancel', () async {
      final picker = _FakeLocalImagePickerService()..nextImage = null;
      final vm = QrStudioViewModel(
        renderService: _FakeQrRenderService(),
        localImagePickerService: picker,
        fileDownloadService: _FakeFileDownloadService(),
        data: 'https://kursorqr.web.app/r/demo',
        initialDesign: const QrDesignConfig(iconId: 'shop'),
      );
      addTearDown(vm.dispose);

      await vm.pickCustomLogo();

      expect(vm.hasCustomLogo, isFalse);
      expect(vm.design.iconId, 'shop');
      expect(vm.statusError, isNull);
    });

    test('pickCustomLogo surfaces picker errors in statusError', () async {
      final picker = _FakeLocalImagePickerService()
        ..nextError = ArgumentError('Image is too large');
      final vm = QrStudioViewModel(
        renderService: _FakeQrRenderService(),
        localImagePickerService: picker,
        fileDownloadService: _FakeFileDownloadService(),
        data: 'https://kursorqr.web.app/r/demo',
      );
      addTearDown(vm.dispose);

      await vm.pickCustomLogo();

      expect(vm.hasCustomLogo, isFalse);
      expect(vm.statusError, contains('Image is too large'));
    });

    test('downloadPng delegates rendered PNG bytes to FileDownloadService',
        () async {
      final downloader = _FakeFileDownloadService();
      final vm = QrStudioViewModel(
        renderService: _FakeQrRenderService(),
        fileDownloadService: downloader,
        localImagePickerService: _FakeLocalImagePickerService(),
        data: 'https://kursorqr.web.app/r/promo',
        slugForFilename: 'promo',
      );
      addTearDown(vm.dispose);

      vm.setExportSize(512);
      final fileName = await vm.downloadPng();

      expect(fileName, 'kursorqr-promo-512px.png');
      expect(downloader.downloads, hasLength(1));
      final downloaded = downloader.downloads.single;
      expect(downloaded.fileName, 'kursorqr-promo-512px.png');
      expect(downloaded.mimeType, 'image/png');
      expect(downloaded.bytes, equals(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47])));
      expect(vm.isExporting, isFalse);
    });
  });

  group('AuthViewModel with AuthUser and AuthFailure', () {
    test('captures AuthFailure message without leaking firebase_auth types',
        () async {
      final authRepo = _FakeAuthRepository(
        initialUser: const AuthUser(
          uid: 'uid-99',
          email: 'user@example.com',
          emailVerified: true,
        ),
      )..nextFailure = const AuthFailure(
          code: 'requires-recent-login',
          message: 'Please sign out and sign back in first.',
        );
      addTearDown(authRepo.close);

      final linkRepo = _FakeQrLinkRepository(const []);
      final vm = AuthViewModel(
        authRepository: authRepo,
        qrLinkRepository: linkRepo,
      );
      addTearDown(vm.dispose);

      expect(vm.user, const AuthUser(uid: 'uid-99', email: 'user@example.com', emailVerified: true));
      expect(await vm.deleteAccountAndAllData(), isFalse);
      expect(linkRepo.deletedAccounts, ['uid-99']);
      expect(vm.errorMessage, 'Please sign out and sign back in first.');
      expect(vm.isBusy, isFalse);
    });
  });
}
