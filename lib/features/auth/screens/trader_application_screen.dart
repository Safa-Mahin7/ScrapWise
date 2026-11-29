import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/sw_button.dart';
import '../../../core/widgets/sw_text_field.dart';
import '../../../l10n/app_localizations.dart';
import '../widgets/auth_components.dart';

class TraderApplicationScreen extends StatefulWidget {
  const TraderApplicationScreen({super.key, this.dio});

  final Dio? dio;

  @override
  State<TraderApplicationScreen> createState() =>
      _TraderApplicationScreenState();
}

class _TraderApplicationScreenState extends State<TraderApplicationScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _business = TextEditingController();
  final _address = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  bool _awaitingCode = false;
  bool _verified = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _mobile,
      _business,
      _address,
      _password,
      _code
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit({bool resend = false}) async {
    if (_busy || (!resend && !(_form.currentState?.validate() ?? false))) {
      return;
    }
    final s = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final response = await (widget.dio ?? ApiClient.instance.dio)
          .post<Map<String, dynamic>>(
        resend
            ? '/api/auth/otp/resend'
            : _awaitingCode
                ? '/api/auth/otp/verify'
                : '/api/auth/trader/apply',
        data: {
          'mobile': _mobile.text.trim(),
          if (!resend && _awaitingCode) ...{
            'purpose': 'registration',
            'code': _code.text.trim(),
          },
          if (!resend && !_awaitingCode) ...{
            'full_name': _name.text.trim(),
            'business_name': _business.text.trim(),
            'business_address': _address.text.trim(),
            'password': _password.text,
          },
        },
      );
      if (!mounted || resend) return;
      if (_awaitingCode &&
          response.data?['account_status'] != 'pending_approval') {
        setState(() => _error = s.adminFailure);
        return;
      }
      setState(() {
        _verified = _awaitingCode;
        _awaitingCode = true;
        _password.clear();
      });
    } on DioException catch (error) {
      if (mounted) {
        setState(() => _error = switch (error.response?.statusCode) {
              400 => s.otpInvalid,
              409 => s.mobileAlreadyRegistered,
              422 => s.registrationDetailsInvalid,
              429 => s.invitationWait,
              _ => s.adminFailure,
            });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return AuthScreenShell(
      title: _verified ? s.pendingApprovalTitle : s.traderApplicationTitle,
      subtitle: _verified
          ? s.traderApplicationVerified
          : _awaitingCode
              ? s.invitationOtp
              : s.traderApplicationHelp,
      onBack: () => context.go(AppConstants.routeLogin),
      child: _verified
          ? SwButton(
              label: s.signIn,
              onPressed: () => context.go(AppConstants.routeLogin))
          : Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_awaitingCode) ...[
                    _field(s.fullName, _name, 2, 120),
                    _field(s.businessName, _business, 2, 150,
                        invalid: s.businessNameRequired),
                    _field(s.businessAddress, _address, 5, 300),
                    SwTextField(
                      controller: _mobile,
                      label: s.mobileNumber,
                      keyboardType: TextInputType.phone,
                      inputFormatters: mobileInputFormatters,
                      validator: (value) => validateMobileNumber(
                          value, s.mobileRequired, s.mobileInvalid),
                    ),
                    const SizedBox(height: 12),
                    SwTextField(
                      controller: _password,
                      label: s.password,
                      obscureText: true,
                      showPasswordLabel: s.showPassword,
                      hidePasswordLabel: s.hidePassword,
                      validator: (value) =>
                          (value?.length ?? 0) < 10 ? s.passwordTooShort : null,
                    ),
                  ] else ...[
                    Text(_mobile.text, textDirection: TextDirection.ltr),
                    const SizedBox(height: 12),
                    SwTextField(
                      controller: _code,
                      label: s.invitationOtp,
                      keyboardType: TextInputType.number,
                      validator: (value) =>
                          RegExp(r'^\d{6}$').hasMatch(value?.trim() ?? '')
                              ? null
                              : s.otpInvalid,
                    ),
                    TextButton(
                        onPressed: _busy ? null : () => _submit(resend: true),
                        child: Text(s.invitationRequestOtp)),
                  ],
                  if (_error case final error?)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: AuthNotice(message: error, isError: true),
                    ),
                  const SizedBox(height: 16),
                  SwButton(
                    label:
                        _awaitingCode ? s.invitationOtp : s.submitApplication,
                    isLoading: _busy,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
    );
  }

  Widget _field(
          String label, TextEditingController controller, int min, int max,
          {String? invalid}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SwTextField(
          controller: controller,
          label: label,
          validator: (value) {
            final length = value?.trim().length ?? 0;
            return length < min || length > max ? invalid ?? label : null;
          },
        ),
      );
}
