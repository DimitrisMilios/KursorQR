import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_config.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../viewmodels/auth_form_viewmodel.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../widgets/clay/clay.dart';
import '../../widgets/shared/brand_icons.dart';
import '../../widgets/shared/brand_logo.dart';
import 'gdpr_policy_dialog.dart';

/// Claymorphism Sign-In & Free Account modal strictly bound to [AuthFormViewModel]
/// and scoped with granular [Selector]s so controls rebuild independently.
class AuthDialog extends StatefulWidget {
  const AuthDialog({
    super.key,
    this.initialIsSignUp = false,
  });

  final bool initialIsSignUp;

  @override
  State<AuthDialog> createState() => _AuthDialogState();
}

class _AuthDialogState extends State<AuthDialog> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _onGoogle(BuildContext context) async {
    final ok = await context.read<AuthFormViewModel>().submitGoogle();
    if (ok && context.mounted) Navigator.of(context).pop();
  }

  Future<void> _onEmailSubmit(BuildContext context) async {
    final ok = await context.read<AuthFormViewModel>().submitEmail();
    if (ok && context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AuthFormViewModel>(
      create: (ctx) => AuthFormViewModel(
        authViewModel: ctx.read<AuthViewModel>(),
        initialIsSignUp: widget.initialIsSignUp,
      ),
      child: Builder(
        builder: (dialogContext) {
          final body = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Selector<AuthFormViewModel, bool>(
                selector: (_, vm) => vm.isSignUp,
                builder: (context, isSignUp, _) => ClaySegmented<bool>(
                  expand: true,
                  selected: isSignUp,
                  puckColor: AppColors.gold,
                  selectedForeground: AppColors.textPrimary,
                  onChanged: context.read<AuthFormViewModel>().setSignUpMode,
                  segments: const [
                    ClaySegment(value: false, label: 'Sign in'),
                    ClaySegment(value: true, label: 'Create account'),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Selector<AuthViewModel, String?>(
                selector: (_, vm) => vm.errorMessage,
                builder: (context, errorMessage, _) {
                  if (errorMessage == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: ClayWell.coral(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        errorMessage,
                        style: const TextStyle(
                          fontSize: AppDimensions.fontBody,
                          fontWeight: FontWeight.w700,
                          color: AppColors.coralDeep,
                        ),
                      ),
                    ),
                  );
                },
              ),
              Selector<AuthViewModel, String?>(
                selector: (_, vm) => vm.infoMessage,
                builder: (context, infoMessage, _) {
                  if (infoMessage == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: ClayWell.mint(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        infoMessage,
                        style: const TextStyle(
                          fontSize: AppDimensions.fontBody,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDeep,
                        ),
                      ),
                    ),
                  );
                },
              ),
              Selector<AuthViewModel, bool>(
                selector: (_, vm) => vm.isBusy,
                builder: (context, isBusy, _) => ClayButton.gold(
                  label: 'Continue with Google',
                  leading: Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const BrandVectorIcon(
                      BrandIconKind.googleG,
                      size: 16,
                      multicolor: true,
                    ),
                  ),
                  expand: true,
                  busy: isBusy,
                  onPressed: isBusy ? null : () => _onGoogle(context),
                ),
              ),
              const SizedBox(height: 18),
              const Center(
                child: ClayLabel('or with email'),
              ),
              const SizedBox(height: 14),
              Selector<AuthFormViewModel, String?>(
                selector: (_, vm) => vm.emailError,
                builder: (context, emailError, _) => ClayField(
                  controller: _emailController,
                  label: 'Email',
                  hint: 'you@domain.com',
                  errorText: emailError,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  onChanged: context.read<AuthFormViewModel>().setEmail,
                  prefix: const Icon(
                    Icons.mail_outline_rounded,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Selector<
                  AuthFormViewModel,
                  ({
                    bool isSignUp,
                    bool obscurePassword,
                    String? passwordError,
                  })>(
                selector: (_, vm) => (
                  isSignUp: vm.isSignUp,
                  obscurePassword: vm.obscurePassword,
                  passwordError: vm.passwordError,
                ),
                builder: (context, pw, _) => ClayField(
                  controller: _passwordController,
                  label: 'Password',
                  hint: pw.isSignUp ? 'At least 6 characters' : 'Your password',
                  errorText: pw.passwordError,
                  obscureText: pw.obscurePassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: pw.isSignUp
                      ? const [AutofillHints.newPassword]
                      : const [AutofillHints.password],
                  onChanged: context.read<AuthFormViewModel>().setPassword,
                  onSubmitted: (_) => _onEmailSubmit(context),
                  prefix: const Icon(
                    Icons.lock_outline_rounded,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                  suffix: ClayIconButton(
                    icon: pw.obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    flat: true,
                    size: 32,
                    iconSize: 18,
                    onPressed: context
                        .read<AuthFormViewModel>()
                        .togglePasswordVisibility,
                  ),
                ),
              ),
              Selector<AuthFormViewModel, bool>(
                selector: (_, vm) => vm.isSignUp,
                builder: (context, isSignUp, _) {
                  if (isSignUp) {
                    return const Padding(
                      padding: EdgeInsets.only(top: 12, bottom: 18),
                      child: Text(
                        'Email sign-ups receive a quick verification link to prevent bot abuse on the free tier.',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: AppDimensions.fontSm,
                          fontWeight: FontWeight.w600,
                          height: 1.45,
                        ),
                      ),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 10),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Selector<AuthViewModel, bool>(
                        selector: (_, vm) => vm.isBusy,
                        builder: (context, isBusy, _) => ClayButton.text(
                          label: 'Forgot password?',
                          size: ClayButtonSize.compact,
                          onPressed: isBusy
                              ? null
                              : context
                                  .read<AuthFormViewModel>()
                                  .sendPasswordReset,
                        ),
                      ),
                    ),
                  );
                },
              ),
              Selector2<AuthFormViewModel, AuthViewModel,
                  ({bool isSignUp, bool isBusy})>(
                selector: (_, formVm, authVm) => (
                  isSignUp: formVm.isSignUp,
                  isBusy: authVm.isBusy,
                ),
                builder: (context, state, _) => ClayButton.primary(
                  label: state.isSignUp ? 'Create free account' : 'Sign in',
                  busyLabel: 'Please wait...',
                  expand: true,
                  busy: state.isBusy,
                  onPressed: state.isBusy ? null : () => _onEmailSubmit(context),
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: ClayButton.text(
                  label: 'Privacy & Cookies',
                  icon: Icons.shield_outlined,
                  size: ClayButtonSize.compact,
                  onPressed: () => showClayDialog<void>(
                    context: context,
                    builder: (_) => const GdprPolicyDialog(),
                  ),
                ),
              ),
            ],
          );

          return Selector<AuthFormViewModel, bool>(
            selector: (_, vm) => vm.isSignUp,
            child: body,
            builder: (context, isSignUp, child) => ClayDialog(
              width: 450,
              title: isSignUp ? 'Create free account' : 'Sign in to KursorQR',
              subtitle: isSignUp
                  ? 'Includes ${AppConfig.maxQrLinksPerAccount} free dynamic QR links.'
                  : 'Welcome back to your workspace.',
              headerIcon: const BrandLogo(size: 36, radius: 10),
              child: child!,
            ),
          );
        },
      ),
    );
  }
}
