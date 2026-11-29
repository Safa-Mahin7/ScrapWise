import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import 'admin_api.dart';

class ManagedInvitationDialog extends StatefulWidget {
  const ManagedInvitationDialog({
    super.key,
    required this.submit,
    this.traderInvitation = false,
    this.teamApi,
    this.catalogApi,
    this.copyCode = false,
  });

  final Future<Map<String, dynamic>> Function(Map<String, dynamic>) submit;
  final bool traderInvitation;
  final AdminApi? teamApi;
  final AdminApi? catalogApi;
  final bool copyCode;

  @override
  State<ManagedInvitationDialog> createState() =>
      _ManagedInvitationDialogState();
}

class _ManagedInvitationDialogState extends State<ManagedInvitationDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _business = TextEditingController();
  final _address = TextEditingController();
  String? _trader;
  String? _token;
  String? _error;
  bool _busy = false;
  bool _copied = false;
  Future<Map<String, dynamic>>? _teams;
  late Future<List<Map<String, dynamic>>> _catalog;
  final _localities = <String>{};
  final _materials = <String>{};

  Future<List<Map<String, dynamic>>> _loadCatalog() => Future.wait([
        widget.catalogApi!.readPlatform('localities'),
        widget.catalogApi!.readPlatform('materials'),
      ]);

  @override
  void initState() {
    super.initState();
    _teams = _findTeams('');
    if (widget.traderInvitation) _catalog = _loadCatalog();
  }

  Future<Map<String, dynamic>>? _findTeams(String search) =>
      widget.teamApi?.read('users', {
        'role': 'trader',
        'status': 'active',
        'search': search.trim(),
      });

  @override
  void dispose() {
    for (final controller in [_name, _mobile, _business, _address]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    final s = AppLocalizations.of(context);
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    if (widget.teamApi != null && _trader == null) {
      setState(() => _error = s.adminSelectTrader);
      return;
    }
    if (widget.traderInvitation &&
        (_localities.isEmpty || _materials.isEmpty)) {
      setState(() => _error = s.priceInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.submit({
        'full_name': _name.text.trim(),
        'mobile': _mobile.text.trim(),
        if (_trader != null) 'trader_id': _trader,
        if (widget.traderInvitation) ...{
          'business_name': _business.text.trim(),
          'business_address': _address.text.trim(),
          'service_localities': _localities.toList(),
          'supported_materials': _materials.toList(),
        },
      });
      if (mounted) {
        setState(() => _token = result['invitation_token'] as String);
      }
    } on DioException catch (error) {
      if (mounted) {
        setState(() => _error = switch (error.response?.statusCode) {
              409 => s.adminInviteConflict,
              422 => s.invitationCheckFailed,
              _ => s.adminFailure,
            });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
          TextEditingController controller, String label, int min, int max,
          {TextInputType? keyboard}) =>
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextFormField(
          controller: controller,
          keyboardType: keyboard,
          decoration: InputDecoration(labelText: label),
          validator: (value) {
            final length = value?.trim().length ?? 0;
            return length < min || length > max ? label : null;
          },
        ),
      );

  Widget _coverage(AppLocalizations s) => FutureBuilder(
        future: _catalog,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return TextButton.icon(
              onPressed: () => setState(() => _catalog = _loadCatalog()),
              icon: const Icon(Icons.refresh),
              label: Text(s.adminFailure),
            );
          }
          if (!snapshot.hasData) return const LinearProgressIndicator();
          final [localities, materials] = snapshot.data!;
          Widget options(String title, List rows, Set<String> selected,
                  String key, String label) =>
              ExpansionTile(
                title: Text(title),
                children: [
                  for (final row in rows)
                    if (row['active'] != false)
                      CheckboxListTile(
                        title: Text(row[label].toString()),
                        value: selected.contains(row[key]),
                        onChanged: _busy
                            ? null
                            : (enabled) => setState(() {
                                  if (enabled == true) {
                                    selected.add(row[key] as String);
                                  } else {
                                    selected.remove(row[key]);
                                  }
                                }),
                      ),
                ],
              );
          return Column(children: [
            options(s.hhLocality, localities['localities'] as List, _localities,
                'locality_id', 'locality_name'),
            options(s.hhMaterialsStep, materials['materials'] as List,
                _materials, 'material_id', 'label'),
          ]);
        },
      );

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final token = _token;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(s.adminInvite),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: token != null
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.adminDeliver),
                      const SizedBox(height: 14),
                      SelectableText(token, textDirection: TextDirection.ltr),
                      if (widget.copyCode)
                        TextButton.icon(
                          onPressed: () async {
                            try {
                              await Clipboard.setData(
                                  ClipboardData(text: token));
                              if (mounted) setState(() => _copied = true);
                            } catch (_) {
                              if (mounted) {
                                setState(() => _error = s.adminFailure);
                              }
                            }
                          },
                          icon:
                              Icon(_copied ? Icons.check : Icons.copy_outlined),
                          label: Text(_copied
                              ? s.traderDeskCodeCopied
                              : MaterialLocalizations.of(context)
                                  .copyButtonLabel),
                        ),
                    ],
                  )
                : Form(
                    key: _form,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.teamApi != null) ...[
                          SearchBar(
                            hintText: s.adminSearch,
                            leading: const Icon(Icons.search),
                            onSubmitted: (value) => setState(() {
                              _trader = null;
                              _teams = _findTeams(value);
                            }),
                          ),
                          FutureBuilder(
                            future: _teams,
                            builder: (context, snapshot) {
                              if (snapshot.connectionState !=
                                  ConnectionState.done) {
                                return const LinearProgressIndicator();
                              }
                              if (snapshot.hasError) {
                                return Text(s.adminFailure);
                              }
                              final items =
                                  snapshot.data?['items'] as List<dynamic>? ??
                                      [];
                              return DropdownButton<String>(
                                isExpanded: true,
                                value: _trader,
                                hint: Text(s.adminSelectTrader),
                                items: [
                                  for (final row in items)
                                    if (row['phone_verified'] == true)
                                      DropdownMenuItem(
                                        value: row['user_id'] as String,
                                        child: Text(
                                            '${row['full_name']} · ${row['mobile']}',
                                            overflow: TextOverflow.ellipsis),
                                      ),
                                ],
                                onChanged: _busy
                                    ? null
                                    : (value) =>
                                        setState(() => _trader = value),
                              );
                            },
                          ),
                        ],
                        _field(_name, s.fullName, 2, 120),
                        _field(_mobile, s.mobileNumber, 8, 30,
                            keyboard: TextInputType.phone),
                        if (widget.traderInvitation) ...[
                          _field(_business, s.businessName, 2, 150),
                          _field(_address, s.businessAddress, 5, 300),
                          _coverage(s),
                        ],
                        if (_error case final error?)
                          Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(error)),
                        if (_busy) const LinearProgressIndicator(),
                      ],
                    ),
                  ),
          ),
        ),
        actions: [
          TextButton(
            onPressed:
                _busy ? null : () => Navigator.pop(context, token != null),
            child: Text(MaterialLocalizations.of(context).closeButtonLabel),
          ),
          if (token == null)
            FilledButton(
                onPressed: _busy ? null : _create, child: Text(s.adminInvite)),
        ],
      ),
    );
  }
}
