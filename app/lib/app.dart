import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_colors.dart';
import 'core/constants/app_dimensions.dart';
import 'core/theme/app_theme.dart';
import 'repositories/auth_repository.dart';
import 'repositories/qr_link_repository.dart';
import 'services/clipboard_service.dart';
import 'services/file_download_service.dart';
import 'services/local_image_picker_service.dart';
import 'services/qr_render_service.dart';
import 'viewmodels/auth_viewmodel.dart';
import 'viewmodels/dashboard_viewmodel.dart';
import 'views/dashboard/dashboard_screen.dart';
import 'views/firebase_error_screen.dart';
import 'views/landing/landing_page.dart';
import 'views/verify_email_screen.dart';
import 'widgets/clay/clay.dart';
import 'widgets/shared/ambient_background.dart';

typedef _AuthRouteKey = ({
  bool isInitializing,
  String? uid,
  String email,
  bool emailVerified,
});

/// Root application widget wiring MVVM dependencies via [MultiProvider],
/// exposing [ClayMotionScope] for reduced-motion support, and painting the
/// warm claymorphism theme.
class KursorQrApp extends StatelessWidget {
  const KursorQrApp({
    super.key,
    this.initError,
    this.authRepository,
    this.qrLinkRepository,
    this.qrRenderService,
    this.clipboardService,
    this.fileDownloadService,
    this.localImagePickerService,
    this.clock,
  });

  final String? initError;
  final AuthRepository? authRepository;
  final QrLinkRepository? qrLinkRepository;
  final QrRenderService? qrRenderService;
  final ClipboardService? clipboardService;
  final FileDownloadService? fileDownloadService;
  final LocalImagePickerService? localImagePickerService;
  final DateTime Function()? clock;

  static Widget _buildMaterialApp({required Widget home}) {
    return MaterialApp(
      title: 'KursorQR — Free GDPR-Compliant Dynamic QR Codes',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(
        tooltipDecoration: const ClayDecoration(
          color: AppColors.clay,
          radius: AppDimensions.radiusClaySm,
          depth: 3,
          lift: 8,
          shadowOpacity: 0.18,
        ),
      ),
      builder: (context, child) => ClayMotionScope.fromMediaQuery(
        child: child ?? const SizedBox.shrink(),
      ),
      home: home,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (initError != null) {
      return _buildMaterialApp(
        home: FirebaseInitErrorScreen(error: initError!),
      );
    }

    return _AppCompositionRoot(
      authRepository: authRepository,
      qrLinkRepository: qrLinkRepository,
      qrRenderService: qrRenderService,
      clipboardService: clipboardService,
      fileDownloadService: fileDownloadService,
      localImagePickerService: localImagePickerService,
      clock: clock,
    );
  }
}

class _AppCompositionRoot extends StatefulWidget {
  const _AppCompositionRoot({
    this.authRepository,
    this.qrLinkRepository,
    this.qrRenderService,
    this.clipboardService,
    this.fileDownloadService,
    this.localImagePickerService,
    this.clock,
  });

  final AuthRepository? authRepository;
  final QrLinkRepository? qrLinkRepository;
  final QrRenderService? qrRenderService;
  final ClipboardService? clipboardService;
  final FileDownloadService? fileDownloadService;
  final LocalImagePickerService? localImagePickerService;
  final DateTime Function()? clock;

  @override
  State<_AppCompositionRoot> createState() => _AppCompositionRootState();
}

class _AppCompositionRootState extends State<_AppCompositionRoot> {
  late final AuthRepository _authRepository;
  late final QrLinkRepository _qrLinkRepository;
  late final QrRenderService _qrRenderService;
  late final ClipboardService _clipboardService;
  late final FileDownloadService _fileDownloadService;
  late final LocalImagePickerService _localImagePickerService;
  late final AuthViewModel _authViewModel;

  @override
  void initState() {
    super.initState();
    _authRepository = widget.authRepository ?? AuthRepository();
    _qrLinkRepository = widget.qrLinkRepository ?? QrLinkRepository();
    _qrRenderService = widget.qrRenderService ?? QrRenderService();
    _clipboardService = widget.clipboardService ?? const ClipboardService();
    _fileDownloadService =
        widget.fileDownloadService ?? const FileDownloadService();
    _localImagePickerService =
        widget.localImagePickerService ?? const LocalImagePickerService();
    _authViewModel = AuthViewModel(
      authRepository: _authRepository,
      qrLinkRepository: _qrLinkRepository,
    );
  }

  @override
  void dispose() {
    _authViewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Wrap MaterialApp in MultiProvider so dialogs pushed onto the root
    // Navigator (e.g. AuthDialog) can read repositories, services, and
    // AuthViewModel directly without prop-drilling.
    return MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: _authRepository),
        Provider<QrLinkRepository>.value(value: _qrLinkRepository),
        Provider<QrRenderService>.value(value: _qrRenderService),
        Provider<ClipboardService>.value(value: _clipboardService),
        Provider<FileDownloadService>.value(value: _fileDownloadService),
        Provider<LocalImagePickerService>.value(
          value: _localImagePickerService,
        ),
        ChangeNotifierProvider<AuthViewModel>.value(value: _authViewModel),
      ],
      child: KursorQrApp._buildMaterialApp(
        home: _AuthRouteGate(clock: widget.clock),
      ),
    );
  }
}

class _AuthRouteGate extends StatelessWidget {
  const _AuthRouteGate({this.clock});

  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    return Selector<AuthViewModel, _AuthRouteKey>(
      selector: (_, vm) => (
        isInitializing: vm.isInitializing,
        uid: vm.user?.uid,
        email: vm.user?.email ?? 'My Account',
        emailVerified: vm.user?.emailVerified ?? false,
      ),
      builder: (context, routeKey, _) {
        if (routeKey.isInitializing) {
          return const Scaffold(
            body: AmbientBackground(
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 3.5,
                  color: AppColors.primary,
                ),
              ),
            ),
          );
        }

        final uid = routeKey.uid;
        if (uid == null) {
          return const LandingPage();
        }

        if (!routeKey.emailVerified) {
          return const VerifyEmailScreen();
        }

        return ChangeNotifierProvider<DashboardViewModel>(
          key: ValueKey(uid),
          create: (ctx) => DashboardViewModel(
            repository: ctx.read<QrLinkRepository>(),
            clipboardService: ctx.read<ClipboardService>(),
            fileDownloadService: ctx.read<FileDownloadService>(),
            clock: clock,
            ownerId: uid,
            ownerEmail: routeKey.email,
          ),
          child: const DashboardScreen(),
        );
      },
    );
  }
}
