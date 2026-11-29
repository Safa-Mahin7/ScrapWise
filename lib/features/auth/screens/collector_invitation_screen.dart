import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/sw_button.dart';
import '../../../core/widgets/sw_text_field.dart';
import '../../../l10n/app_localizations.dart';
import '../widgets/auth_components.dart';

class CollectorInvitationScreen extends StatefulWidget {
  const CollectorInvitationScreen({super.key, this.trader = false, this.dio});

  final bool trader;
  final Dio? dio;

  @override
  State<CollectorInvitationScreen> createState() =>
      _CollectorInvitationScreenState();
}

class _CollectorInvitationScreenState extends State<CollectorInvitationScreen> {
  final _form = GlobalKey<FormState>();
  final _token = TextEditingController();
  final _mobile = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _requested = false;
  bool _working = false;
  bool _complete = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in [_token, _mobile, _code, _password]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_working || !(_form.currentState?.validate() ?? false)) return;
    final strings = AppLocalizations.of(context);
    setState(() {
      _working = true;
      _error = null;
    });
    final role = widget.trader ? 'trader' : 'collector';
    try {
      await (widget.dio ?? ApiClient.instance.dio).post<void>(
        '/api/auth/$role/activate${_requested ? '' : '/request-otp'}',
        data: {
          'mobile': _mobile.text.trim(),
          'invitation_token': _token.text.trim(),
          if (_requested) ...{
            'code': _code.text.trim(),
            'password': _password.text
          },
        },
      );
      if (!mounted) return;
      setState(() {
        _complete = _requested;
        _requested = true;
        if (_complete) {
          _token.clear();
          _code.clear();
          _password.clear();
        }
      });
    } on DioException catch (error) {
      if (mounted) {
        setState(() => _error = switch (error.response?.statusCode) {
              400 || 409 || 422 => strings.invitationCheckFailed,
              429 => strings.invitationWait,
              _ => strings.adminFailure,
            });
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return AuthScreenShell(
      title: widget.trader
          ? strings.traderInvitationTitle
          : strings.collectorInvitationTitle,
      subtitle:
          _complete ? strings.invitationActivated : strings.invitationSteps,
      onBack: () => context.go(AppConstants.routeLogin),
      child: _complete
          ? SwButton(
              label: strings.signIn,
              onPressed: () => context.go(AppConstants.routeLogin))
          : Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwTextField(
                    controller: _token,
                    label: strings.invitationCode,
                    obscureText: true,
                    showPasswordLabel: strings.showPassword,
                    hidePasswordLabel: strings.hidePassword,
                    validator: (value) => (value?.trim().length ?? 0) < 20
                        ? strings.invitationCodeRequired
                        : null,
                  ),
                  const SizedBox(height: 16),
                  SwTextField(
                    controller: _mobile,
                    label: strings.mobileNumber,
                    keyboardType: TextInputType.phone,
                    inputFormatters: mobileInputFormatters,
                    validator: (value) => validateMobileNumber(
                        value, strings.mobileRequired, strings.mobileInvalid),
                  ),
                  if (_requested) ...[
                    const SizedBox(height: 16),
                    SwTextField(
                      controller: _code,
                      label: strings.invitationOtp,
                      keyboardType: TextInputType.number,
                      validator: (value) =>
                          RegExp(r'^\d{6}$').hasMatch(value?.trim() ?? '')
                              ? null
                              : strings.invitationOtp,
                    ),
                    const SizedBox(height: 16),
                    SwTextField(
                      controller: _password,
                      label: strings.password,
                      obscureText: true,
                      showPasswordLabel: strings.showPassword,
                      hidePasswordLabel: strings.hidePassword,
                      validator: (value) => (value?.length ?? 0) < 10
                          ? strings.passwordTooShort
                          : null,
                    ),
                    TextButton(
                      onPressed: _working
                          ? null
                          : () => setState(() {
                                _requested = false;
                                _code.clear();
                                _password.clear();
                              }),
                      child: Text(strings.invitationRequestOtp),
                    ),
                  ],
                  if (_error case final error?)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: AuthNotice(message: error, isError: true),
                    ),
                  const SizedBox(height: 20),
                  SwButton(
                    label: _requested
                        ? strings.activateInvitation
                        : strings.invitationRequestOtp,
                    isLoading: _working,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
    );
  }
}
