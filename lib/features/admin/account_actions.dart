import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import 'admin_api.dart';

Future<bool> changeAccountStatus(
    BuildContext context, AdminApi api, Map<String, dynamic> row) async {
  final s = AppLocalizations.of(context);
  final suspend = row['status'] == 'active';
  final action = suspend ? 'suspend' : 'reactivate';
  final label = suspend ? s.adminSuspendUser : s.adminReactivateUser;
  var reason = '';
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(label),
      content: TextField(
        maxLength: 500,
        decoration: InputDecoration(labelText: s.priceReason),
        onChanged: (value) => reason = value.trim(),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
        FilledButton(
            onPressed: () {
              if (reason.length >= 3) Navigator.pop(context, true);
            },
            child: Text(label)),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;
  final id = Uri.encodeComponent(row['user_id'] as String);
  try {
    await api.writePlatform('users/$id/$action', {'reason': reason});
    return true;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.adminFailure)),
      );
    }
    return false;
  }
}

Future<bool> configureServiceProfile(
    BuildContext context, AdminApi api, Map<String, dynamic> row) async {
  final s = AppLocalizations.of(context);
  try {
    final id = Uri.encodeComponent(row['user_id'] as String);
    final review = await api.readPlatform('admin/traders/$id/service-request');
    if (!context.mounted) return false;
    final request = review['request'];
    if (request is Map<String, dynamic> && request['status'] == 'pending') {
      final decision = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(s.inventoryCoverageRequest),
          content: Text([
            row['full_name'],
            (request['service_localities'] as List).join(', '),
            (request['supported_materials'] as List).join(', '),
          ].whereType<String>().join('\n')),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialog),
                child:
                    Text(MaterialLocalizations.of(dialog).cancelButtonLabel)),
            OutlinedButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(s.adminReject)),
            FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(s.adminApprove)),
          ],
        ),
      );
      if (decision == null || !context.mounted) return false;
      await api.writePlatform('traders/$id/service-request', {
        'request_id': request['request_id'],
        'approve': decision,
      });
      return true;
    }
    final catalog = await Future.wait([
      api.readPlatform('localities'),
      api.readPlatform('materials'),
    ]);
    if (!context.mounted) return false;
    final localityRows = (catalog[0]['localities'] as List)
        .where((entry) => entry['active'] == true);
    final materialRows = (catalog[1]['materials'] as List);
    final selectedLocalities =
        ((row['service_localities'] as List?) ?? []).cast<String>().toSet();
    final selectedMaterials =
        ((row['supported_materials'] as List?) ?? []).cast<String>().toSet();
    selectedLocalities
        .retainAll(localityRows.map((entry) => entry['locality_id']));
    selectedMaterials
        .retainAll(materialRows.map((entry) => entry['material_id']));
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          Widget options(String label, Iterable<dynamic> entries,
                  Set<String> selected, String idKey, String nameKey) =>
              ExpansionTile(
                title: Text(label),
                initiallyExpanded: true,
                children: [
                  for (final entry in entries)
                    CheckboxListTile(
                      value: selected.contains(entry[idKey]),
                      title: Text(entry[nameKey] as String),
                      onChanged: (value) => update(() {
                        final id = entry[idKey] as String;
                        if (value == true) {
                          selected.add(id);
                        } else {
                          selected.remove(id);
                        }
                      }),
                    ),
                ],
              );
          return AlertDialog(
            title: Text(s.adminServiceProfile),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(children: [
                  options(s.hhLocality, localityRows, selectedLocalities,
                      'locality_id', 'locality_name'),
                  options(s.hhMaterialsStep, materialRows, selectedMaterials,
                      'material_id', 'label'),
                ]),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                      MaterialLocalizations.of(context).cancelButtonLabel)),
              FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child:
                      Text(MaterialLocalizations.of(context).saveButtonLabel)),
            ],
          );
        },
      ),
    );
    if (confirmed != true || !context.mounted) return false;
    await api.writePlatform('traders/$id/service-area', {
      'service_localities': selectedLocalities.toList(),
      'supported_materials': selectedMaterials.toList(),
    });
    return true;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.adminFailure)),
      );
    }
    return false;
  }
}
