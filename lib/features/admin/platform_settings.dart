import 'admin_analytics.dart';
import '../household/models/scrap_material.dart';
import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import 'admin_api.dart';

enum AdminPlatformSection { materials, localities, partners, audit, reports }

class PlatformSettings extends StatefulWidget {
  const PlatformSettings(
      {super.key,
      required this.api,
      required this.section,
      this.embedded = false});
  final AdminApi api;
  final AdminPlatformSection section;

  final bool embedded;

  @override
  State<PlatformSettings> createState() => _PlatformSettingsState();
}

class _PlatformSettingsState extends State<PlatformSettings> {
  int _offset = 0;
  int _days = 30;
  late var _data = _load();
  bool _saving = false;

  Future<Map<String, dynamic>> _load() => switch (widget.section) {
        AdminPlatformSection.materials =>
          widget.api.readPlatform('materials', {'include_inactive': true}),
        AdminPlatformSection.localities =>
          widget.api.readPlatform('localities'),
        AdminPlatformSection.partners =>
          widget.api.readPlatform('admin/ewaste/partners', {'offset': _offset}),
        AdminPlatformSection.audit =>
          widget.api.readPlatform('admin/audit-logs', {'offset': _offset}),
        AdminPlatformSection.reports =>
          widget.api.readPlatform('admin/reports', {'days': _days}),
      };

  String _title(AppLocalizations s) => switch (widget.section) {
        AdminPlatformSection.materials => s.hhMaterialsStep,
        AdminPlatformSection.localities => s.hhLocality,
        AdminPlatformSection.partners => s.platformRecoveryPartners,
        AdminPlatformSection.audit => s.adminActivityLogs,
        AdminPlatformSection.reports => s.platformReports,
      };

  Future<void> _edit([Map<String, dynamic>? row]) async {
    if (_saving) return;
    final s = AppLocalizations.of(context);
    final form = GlobalKey<FormState>();
    final section = widget.section;
    final material = section == AdminPlatformSection.materials;
    final locality = section == AdminPlatformSection.localities;
    final identifier = material ? 'material_id' : 'locality_id';
    final values = <String, dynamic>{};
    var active = row?['active'] as bool? ?? true;
    var verified = row?['verified'] as bool? ?? false;
    var type = row?['partner_type'] as String? ?? 'recycler';
    final fields = material
        ? {
            'material_id': s.hhMaterialsStep,
            'label': s.platformDisplayName,
            'category': s.platformCategory,
            'quality_grades': s.priceGrade,
          }
        : locality
            ? {
                'service_notes': s.platformNotes,
              }
            : {
                'name': s.platformDisplayName,
                'locality_id': s.hhLocality,
                'authorization_ref': s.platformAuthorization,
                'contact_info': s.mobileNumber,
                'recovery_guidance': s.platformNotes,
              };
    final selected = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(_title(s)),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Form(
                key: form,
                child: Column(
                  children: [
                    if (locality) Text(row!['locality_name'] as String),
                    for (final field in fields.entries)
                      TextFormField(
                        readOnly:
                            row != null && material && field.key == identifier,
                        initialValue: switch (row?[field.key]) {
                          final List entries => entries.join(', '),
                          final String text => text,
                          _ => '',
                        },
                        decoration: InputDecoration(labelText: field.value),
                        validator: (input) {
                          if (field.key == 'service_notes' ||
                              field.key == 'recovery_guidance') {
                            return null;
                          }
                          return (input?.trim().isEmpty ?? true)
                              ? s.priceInvalid
                              : null;
                        },
                        onSaved: (input) => values[field.key] =
                            field.key == 'quality_grades'
                                ? input!
                                    .split(',')
                                    .map((item) => item.trim())
                                    .toList()
                                : input!.trim(),
                      ),
                    if (material || locality)
                      SwitchListTile(
                        value: active,
                        title: Text(s.adminActive),
                        onChanged: (value) => update(() => active = value),
                      )
                    else ...[
                      DropdownButtonFormField<String>(
                        initialValue: type,
                        decoration:
                            InputDecoration(labelText: s.platformCategory),
                        items: {
                          'recycler': s.platformRecycler,
                          'refurbisher': s.platformRefurbisher,
                          'collection_center': s.platformCollectionCenter,
                        }
                            .entries
                            .map((entry) => DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(entry.value),
                                ))
                            .toList(),
                        onChanged: (value) => type = value!,
                      ),
                      SwitchListTile(
                        value: verified,
                        title: Text(s.platformVerified),
                        onChanged: (value) => update(() => verified = value),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child:
                    Text(MaterialLocalizations.of(context).cancelButtonLabel)),
            FilledButton(
                onPressed: () {
                  if (!form.currentState!.validate()) return;
                  form.currentState!.save();
                  Navigator.pop(context, true);
                },
                child: Text(MaterialLocalizations.of(context).saveButtonLabel)),
          ],
        ),
      ),
    );
    if (selected != true || !mounted) return;
    setState(() => _saving = true);
    final partnerId = row?['partner_id'] as String?;
    final endpoint = material
        ? 'materials'
        : locality
            ? 'localities/service-area'
            : partnerId == null
                ? 'ewaste/partners'
                : 'ewaste/partners/${Uri.encodeComponent(partnerId)}';
    try {
      await widget.api.writePlatform(endpoint, {
        ...values,
        if (material || locality) 'active': active,
        if (locality) identifier: row![identifier],
        if (!material && !locality) ...{
          'verified': verified,
          'partner_type': type
        },
      });
      if (mounted) setState(() => _data = _load());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.adminFailure)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _bookingSlots(BuildContext context, AppLocalizations s, List rows) {
    const slots = ['morning', 'afternoon', 'evening'];
    final labels = [s.hhMorning, s.hhAfternoon, s.hhEvening];
    final days = MaterialLocalizations.of(context).narrowWeekdays;
    final counts = {
      for (final row in rows)
        (row['weekday'], row['slot']): row['requests'] as int,
    };
    final peak = counts.values.reduce((a, b) => a > b ? a : b);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s.collectionDemand),
      Row(children: [
        const SizedBox(width: 26),
        for (final label in labels)
          Expanded(
              child: Text(label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11))),
      ]),
      for (var day = 1; day <= 7; day++)
        Row(children: [
          SizedBox(width: 26, child: Text(days[day % 7])),
          for (final slot in slots)
            Expanded(child: Builder(builder: (context) {
              final count = counts[(day, slot)] ?? 0;
              return Container(
                margin: const EdgeInsets.all(2),
                padding: const EdgeInsets.all(4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: const Color(0xffa8c5a0).withValues(
                        alpha: peak > 0 ? .14 + .75 * count / peak : .14),
                    borderRadius: BorderRadius.circular(4)),
                child: Text('$count'),
              );
            })),
        ]),
    ]);
  }

  Widget _reports(AppLocalizations s, Map<String, dynamic> data) {
    Widget bars(String title, List rows, String field,
            String Function(String) label) =>
        Card(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title),
                    const SizedBox(height: 8),
                    AdminBars(values: {
                      for (final row in rows)
                        if (row[field] is num)
                          label(row['key'].toString()): row[field] as num,
                    })
                  ],
                )));
    final counts = data['outcomes'] as List;
    final total =
        counts.fold<int>(0, (sum, row) => sum + (row['collections'] as int));
    final groups = {
      'outcomes': s.platformOutcomes,
      'by_material': s.hhMaterialsStep,
      'by_locality': s.hhLocality,
      'by_trader': s.adminTraders,
      'by_collector': s.adminCollectors,
      'by_day': s.adminDate,
      if (data.containsKey('by_week')) 'by_week': 'ISO 8601 · W',
      if (data.containsKey('by_month')) 'by_month': 'YYYY-MM',
    };
    final states = {
      'confirmed': s.hhCompleted,
      'disputed': s.hhDisputed,
      'awaiting_household_confirmation': s.hhAwaiting,
      'cancelled': s.hhCancelled,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("${data['start_date']} – ${data['end_date']}"),
        if ((data['totals'] as List?)?.firstOrNull case final Map summary)
          Row(children: [
            Expanded(
                child: ListTile(
                    title: Text(s.commandRecovered),
                    subtitle: Text(s.collectionWeightValue(
                        (summary['weight_kg'] as num).toStringAsFixed(2))))),
            Expanded(
                child: ListTile(
                    title: Text(s.commandConfirmedValue),
                    subtitle: Text(
                        "₹${(summary['value_inr'] as num).toStringAsFixed(2)}"))),
          ]),
        Card(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.hhMaterialsStep),
                    AdminComposition(values: {
                      for (final row in data['by_material'] as List? ?? [])
                        bookingMaterialLabel(row['key'].toString()):
                            row['weight_kg'] as num,
                    }),
                  ],
                ))),
        bars(s.hhLocality, data['by_locality'] as List? ?? [], 'weight_kg',
            (name) => name),
        if ((data['by_day'] as List? ?? []).isNotEmpty)
          bars(s.adminDate, data['by_day'] as List, 'collections',
              (date) => date),
        if ((data['booking_slots'] as List? ?? []).isNotEmpty)
          Card(
              child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: _bookingSlots(
                      context, s, data['booking_slots'] as List))),
        if (data['pickup_requests'] case final num pickups)
          ListTile(title: Text(s.hhPickups), trailing: Text('$pickups')),
        for (final group in groups.entries)
          ExpansionTile(
            title: Text(group.value),
            initiallyExpanded: group.key == 'outcomes',
            children: [
              if ((data[group.key] as List).isEmpty) Text(s.adminEmpty),
              for (final row in data[group.key] as List)
                ListTile(
                  title:
                      Text(states[row['key']] ?? row['key']?.toString() ?? ''),
                  trailing: Text(row['weight_kg'] != null
                      ? s.collectionWeightValue(
                          (row['weight_kg'] as num).toStringAsFixed(2))
                      : group.key == 'outcomes' && total > 0
                          ? "${row['collections']} · ${(100 * (row['collections'] as num) / total).toStringAsFixed(1)}%"
                          : row['collections'].toString()),
                ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final section = widget.section;
    final isReport = section == AdminPlatformSection.reports;
    final isAudit = section == AdminPlatformSection.audit;
    final canAdd = section == AdminPlatformSection.materials ||
        section == AdminPlatformSection.partners;
    final key = switch (section) {
      AdminPlatformSection.materials => 'materials',
      AdminPlatformSection.localities => 'localities',
      _ => 'items',
    };
    return Scaffold(
      appBar: AppBar(
          automaticallyImplyLeading: !widget.embedded, title: Text(_title(s))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 850),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (canAdd)
                    FilledButton.icon(
                      onPressed: _saving ? null : () => _edit(),
                      icon: const Icon(Icons.add),
                      label: Text(s.platformAdd),
                    ),
                  if (isReport)
                    DropdownButton<int>(
                      value: _days,
                      items: [7, 30, 90]
                          .map((days) => DropdownMenuItem(
                                value: days,
                                child: Text(s.platformDays(days.toString())),
                              ))
                          .toList(),
                      onChanged: (days) => setState(() {
                        _days = days!;
                        _data = _load();
                      }),
                    ),
                  IconButton(
                    tooltip: s.hhRefresh,
                    onPressed:
                        _saving ? null : () => setState(() => _data = _load()),
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              FutureBuilder(
                future: _data,
                builder: (context, snapshot) {
                  if (_saving ||
                      snapshot.connectionState != ConnectionState.done) {
                    return const LinearProgressIndicator();
                  }
                  final data = snapshot.data;
                  if (data == null) return Text(s.adminFailure);
                  if (isReport) return _reports(s, data);
                  final rows = (data[key] as List).cast<Map<String, dynamic>>();
                  return Column(
                    children: [
                      if (rows.isEmpty) Text(s.adminEmpty),
                      for (final row in rows)
                        ListTile(
                          title: Text((row['label'] ??
                                  row['locality_name'] ??
                                  row['name'] ??
                                  row['action'])
                              .toString()),
                          subtitle: Text([
                            row['category'],
                            row['locality_id'],
                            row['authorization_ref'],
                            row['target_id'],
                            row['created_at'],
                          ].whereType<String>().join(' · ')),
                          onTap: isAudit ? null : () => _edit(row),
                          trailing:
                              isAudit ? null : const Icon(Icons.edit_outlined),
                        ),
                      if (_offset > 0 || data['has_more'] == true)
                        Row(children: [
                          IconButton(
                            tooltip: s.adminPrevious,
                            onPressed: _offset == 0
                                ? null
                                : () => setState(() {
                                      _offset -= 25;
                                      _data = _load();
                                    }),
                            icon: const Icon(Icons.chevron_left),
                          ),
                          IconButton(
                            tooltip: s.adminNext,
                            onPressed: data['has_more'] != true
                                ? null
                                : () => setState(() {
                                      _offset += 25;
                                      _data = _load();
                                    }),
                            icon: const Icon(Icons.chevron_right),
                          ),
                        ]),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
