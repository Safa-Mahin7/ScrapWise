import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/sw_button.dart';
import '../../../core/widgets/sw_text_field.dart';
import '../../../l10n/app_localizations.dart';
import '../services/google_identity_provider.dart';
import '../services/session_controller.dart';
import '../widgets/auth_components.dart';
import '../widgets/google_sign_in_action_button.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.isLoading = false,
    this.sessionController,
    this.googleIdentityProvider,
  });

  final bool isLoading;
  final SessionController? sessionController;
  final GoogleIdentityProvider? googleIdentityProvider;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _mobileController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();

  late final SessionController _session;

  @override
  void initState() {
    super.initState();
    _session = widget.sessionController ?? SessionController.instance;
  }

  String? _errorMessage;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _mobileController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _onSignIn() async {
    if (_isSubmitting || widget.isLoading) return;

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      // Login and verify identity via the protected /api/auth/me endpoint.
      final verifiedUser = await _session.signIn(
        mobile: _mobileController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;
      final dashboard =
          SessionController.dashboardForRole(verifiedUser['role']);
      if (dashboard == null) {
        throw StateError('Unsupported account role');
      }
      // The router also redirects automatically when the session changes.
      context.go(dashboard);
    } on DioException catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = _passwordLoginError(
          error,
          AppLocalizations.of(context),
        );
      });
    } on StateError catch (_) {
      if (!mounted) return;

      setState(() {
        _errorMessage =
            'Could not verify your login session. Please try again.';
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _errorMessage = 'An unexpected login error occurred.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  String _passwordLoginError(DioException error, AppLocalizations l10n) {
    return switch (error.response?.statusCode) {
      401 => l10n.loginInvalid,
      403 => l10n.accountAwaitingVerification,
      422 => l10n.loginDetailsInvalid,
      429 => l10n.authRateLimited,
      503 => l10n.authServiceUnavailable,
      _ => error.response == null
          ? l10n.authNetworkUnavailable
          : l10n.errorGeneric,
    };
  }

  Future<void> _onGoogleSignIn(String idToken) async {
    if (_isSubmitting || widget.isLoading) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final verifiedUser = await _session.signInWithGoogle(idToken: idToken);
      if (!mounted) return;
      final dashboard =
          SessionController.dashboardForRole(verifiedUser['role']);
      if (dashboard == null) {
        throw StateError('Unsupported account role');
      }
      context.go(dashboard);
    } on DioException catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _errorMessage = switch (error.response?.statusCode) {
          401 => l10n.googleIdentityInvalid,
          403 => l10n.googleAccountUnavailable,
          404 => l10n.googleAccountNotLinked,
          429 => l10n.authRateLimited,
          503 => l10n.googleVerificationUnavailable,
          _ => error.response == null
              ? l10n.authNetworkUnavailable
              : l10n.googleSignInFailed,
        };
      });
    } on StateError {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppLocalizations.of(context).googleSignInFailed;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppLocalizations.of(context).googleSignInFailed;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _onGoogleError(Object error) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _errorMessage = error is GoogleIdentityConfigurationException
          ? l10n.googleConfigurationMissing
          : l10n.googleSignInFailed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return AuthScreenShell(
      title: l10n.signInToAccount,
      subtitle: AppConstants.appName,
      onBack: () => context.go(AppConstants.routeLanding),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwTextField(
              controller: _mobileController,
              label: l10n.mobileNumber,
              hint: l10n.mobileHint,
              keyboardType: TextInputType.phone,
              prefixIcon: Icons.phone_android_rounded,
              textInputAction: TextInputAction.next,
              onFieldSubmitted: (_) {
                _passwordFocus.requestFocus();
              },
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              autofillHints: const [
                AutofillHints.telephoneNumber,
              ],
              validator: (value) => validateMobileNumber(
                value,
                l10n.mobileRequired,
                l10n.mobileInvalid,
              ),
            ),
            const SizedBox(height: 16),
            SwTextField(
              controller: _passwordController,
              label: l10n.password,
              hint: l10n.passwordHint,
              obscureText: true,
              showPasswordLabel: l10n.showPassword,
              hidePasswordLabel: l10n.hidePassword,
              prefixIcon: Icons.lock_outline_rounded,
              focusNode: _passwordFocus,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) {
                _onSignIn();
              },
              autofillHints: const [
                AutofillHints.password,
              ],
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return l10n.passwordRequired;
                }

                return null;
              },
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: () {
                  context.go(AppConstants.routeForgotPassword);
                },
                child: Text(l10n.forgotPassword),
              ),
            ),
            if (_errorMessage != null) ...[
              AuthNotice(
                message: _errorMessage!,
                isError: true,
              ),
              const SizedBox(height: 16),
            ],
            SwButton(
              label: l10n.signIn,
              onPressed: (_isSubmitting || widget.isLoading) ? null : _onSignIn,
              isLoading: _isSubmitting || widget.isLoading,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.orContinueWithGoogle,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall,
            ),
            const SizedBox(height: 12),
            GoogleSignInActionButton(
              label: l10n.continueWithGoogle,
              provider: widget.googleIdentityProvider,
              disabled: _isSubmitting || widget.isLoading,
              onIdToken: _onGoogleSignIn,
              onError: _onGoogleError,
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: (_isSubmitting || widget.isLoading)
                  ? null
                  : () => context.go(AppConstants.routeLinkGoogle),
              child: Text(l10n.linkGoogleAccount),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  l10n.noAccount,
                  style: AppTextStyles.bodySmall,
                ),
                TextButton(
                  onPressed: () {
                    context.go(AppConstants.routeRegister);
                  },
                  child: Text(l10n.createAccount),
                ),
              ],
            ),
            Center(
              child: PopupMenuButton<String>(
                enabled: !_isSubmitting && !widget.isLoading,
                onSelected: (route) => context.go(route),
                itemBuilder: (_) => [
                  PopupMenuItem(
                      value: AppConstants.routeTraderApplication,
                      child: Text(l10n.traderApplicationTitle)),
                  PopupMenuItem(
                      value: AppConstants.routeTraderInvitation,
                      child: Text(l10n.traderInvitationTitle)),
                  PopupMenuItem(
                      value: AppConstants.routeCollectorInvitation,
                      child: Text(l10n.collectorInvitationTitle)),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(l10n.adminInvites),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
