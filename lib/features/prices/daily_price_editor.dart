import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../household/models/scrap_material.dart';
import 'market_price_management.dart';

String _dateKey(DateTime date) => date.toIso8601String().split('T').first;

class DailyPriceEditor extends StatefulWidget {
  const DailyPriceEditor({super.key, required this.dio, this.embedded = false});

  final Dio dio;

  final bool embedded;

  @override
  State<DailyPriceEditor> createState() => _DailyPriceEditorState();
}

class _DailyPriceEditorState extends State<DailyPriceEditor> {
  final _catalog = ScrapMaterial.standardMaterials;
  final _fields = <String, TextEditingController>{};
  final _catalogSettings = <String, Map<String, dynamic>>{};
  final _markets = <String, String>{};
  var _previous = <String, Map<String, dynamic>>{};
  String _stage = 'household_buying';
  String _grade = 'standard';
  String _locality = 'ballari_general';
  String _search = '';
  bool _onlyChanged = false;
  bool _busy = true;
  bool _failed = false;
  bool _catalogLoaded = false;
  late DateTime _date;
  final _form = GlobalKey<FormState>();
  final _editorStorage = PageStorageBucket();
  final _expandedCategories = ScrapMaterialCategory.values.toSet();

  @override
  void initState() {
    super.initState();
    final ist = DateTime.now().toUtc().add(const Duration(minutes: 330));
    _date = DateTime(ist.year, ist.month, ist.day);
    for (final material in _catalog) {
      _fields[material.id.toLowerCase()] = TextEditingController();
    }
    _load();
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load({Map<String, String> drafts = const {}}) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      if (!_catalogLoaded) {
        final catalog = await Future.wait([
          widget.dio.get<Map<String, dynamic>>('/api/platform/materials'),
          widget.dio.get<Map<String, dynamic>>('/api/platform/localities'),
        ]);
        if (!mounted) return;
        for (final row in (catalog[0].data!['materials'] as List)
            .cast<Map<String, dynamic>>()) {
          _catalogSettings[row['material_id'] as String] = row;
        }
        for (final row in (catalog[1].data!['localities'] as List)
            .cast<Map<String, dynamic>>()) {
          if (row['active'] == true) {
            _markets[row['locality_id'] as String] =
                row['locality_name'] as String;
          }
        }
        _catalogLoaded = true;
      }
      final response = await widget.dio.get<Map<String, dynamic>>(
        '/api/prices/published',
        queryParameters: {
          'as_of': _dateKey(_date),
          'market_stage': _stage,
          'locality_id': _locality,
          'quality_grade': _grade,
        },
      );
      if (!mounted) return;
      final rows =
          (response.data!['prices'] as List).cast<Map<String, dynamic>>();
      final previous = <String, Map<String, dynamic>>{};
      for (final row in rows) {
        final rate = row['rate_per_kg'];
        if (rate != null && (rate is! num || !rate.isFinite || rate <= 0)) {
          throw const FormatException('Invalid published rate');
        }
        if (rate != null) previous[row['material_id'] as String] = row;
      }
      _previous = previous;
      for (final entry in _fields.entries) {
        final value = _previous[entry.key]?['rate_per_kg'] as num?;
        entry.value.text = drafts[entry.key] ?? value?.toStringAsFixed(2) ?? '';
      }
    } catch (_) {
      if (mounted) _failed = true;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _enabled(String id) =>
      (_catalogSettings[id]?['quality_grades'] as List?)?.contains(_grade) ==
      true;

  bool _changed(String id) {
    final raw = _fields[id]!.text.trim();
    if (!_enabled(id) || raw.isEmpty) return false;
    return double.tryParse(raw) != _previous[id]?['rate_per_kg'];
  }

  bool _validRate(String value) {
    final amount = double.tryParse(value);
    return amount != null &&
        amount.isFinite &&
        amount >= 0.01 &&
        RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(value);
  }

  Future<void> _review() async {
    final changes = _fields.keys.where(_changed).toList();
    if (changes.isEmpty) return;
    final s = AppLocalizations.of(context);
    if (changes.any((id) => !_validRate(_fields[id]!.text.trim()))) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.priceInvalid)));
      return;
    }
    final form = GlobalKey<FormState>();
    final rates = [
      for (final id in changes)
        {
          'material_id': id,
          'rate_per_kg': double.parse(_fields[id]!.text.trim()),
          'expected_price_id': _previous[id]?['price_id'],
        },
    ];
    var source = '';
    var reference = '';
    final publish = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.priceReviewBatch),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(s.priceEffectiveDateValue(_dateKey(_date))),
                  Text(_stageLabel(s, _stage)),
                  Text("${_markets[_locality] ?? s.hhBallari} · $_grade"),
                  for (final row in rates)
                    ListTile(
                      dense: true,
                      title: Text(_catalog
                          .firstWhere(
                              (m) => m.id.toLowerCase() == row['material_id'])
                          .name),
                      trailing: Text(s.pricePerKg(
                          (row['rate_per_kg'] as num).toStringAsFixed(2))),
                    ),
                  TextFormField(
                    maxLength: 128,
                    decoration: InputDecoration(labelText: s.priceSource),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? s.priceInvalid
                        : null,
                    onSaved: (value) => source = value!.trim(),
                  ),
                  TextFormField(
                    maxLength: 256,
                    decoration: InputDecoration(labelText: s.priceEvidence),
                    onSaved: (value) => reference = value!.trim(),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () {
              if (!form.currentState!.validate()) return;
              form.currentState!.save();
              Navigator.pop(context, true);
            },
            child: Text(s.pricePublishBatch),
          ),
        ],
      ),
    );
    if (publish != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.dio
          .post<Map<String, dynamic>>('/api/prices/publish-batch', data: {
        'effective_date': _dateKey(_date),
        'locality_id': _locality,
        'market_stage': _stage,
        'quality_grade': _grade,
        'source_name': source,
        'source_reference': reference.isEmpty ? null : reference,
        'observed_at': DateTime.now().toUtc().toIso8601String(),
        'rates': rates,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.priceBatchPublished)));
      _onlyChanged = false;
      await _load();
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.response?.statusCode == 409
            ? s.priceBatchConflict
            : s.adminFailure),
      ));
    }
  }

  String _stageLabel(AppLocalizations s, String stage) => switch (stage) {
        'trader_buying' => s.priceTraderBuying,
        'trader_selling' => s.priceTraderSelling,
        _ => s.priceHouseholdBuying,
      };

  Widget _scopeField(String name, String value, Map<String, String> choices,
      bool editable, ValueChanged<String> select) {
    return DropdownButtonFormField<String>(
      key: ValueKey((name, value)),
      initialValue: value,
      decoration: InputDecoration(labelText: name),
      isExpanded: true,
      items: [
        for (final entry in choices.entries)
          DropdownMenuItem(value: entry.key, child: Text(entry.value)),
      ],
      onChanged: editable
          ? (value) {
              if (value != null) {
                select(value);
                _load();
              }
            }
          : null,
    );
  }

  Widget _row(AppLocalizations s, ScrapMaterial material) {
    final id = material.id.toLowerCase();
    final previous = _previous[id];
    final prior = previous?['rate_per_kg'] as num?;
    final enabled = !_busy && !_failed && _enabled(id);
    final edit = double.tryParse(_fields[id]!.text.trim());
    final diff =
        prior == null || edit == null || !edit.isFinite ? null : edit - prior;
    final meta = [
      prior == null
          ? s.priceUnavailable
          : s.pricePrevious(s.pricePerKg(prior.toStringAsFixed(2))),
      if (previous?['published_at'] case final String stamp)
        if (DateTime.tryParse(stamp) case final DateTime publishedAt)
          s.pricePublishedAt(
              _dateKey(publishedAt.toUtc().add(const Duration(minutes: 330)))),
      if (prior != null) s.platformVerified,
      if (_changed(id)) s.priceDraft,
      if (diff != null && diff.abs() >= 0.005)
        "${diff > 0 ? '+' : ''}${s.pricePerKg(diff.toStringAsFixed(2))}",
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: Row(
        children: [
          Icon(material.icon),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(material.name,
                    style: Theme.of(context).textTheme.titleSmall),
                Text(meta, style: Theme.of(context).textTheme.bodySmall),
              ])),
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: TextFormField(
              key: ValueKey(material.id),
              controller: _fields[id],
              enabled: enabled,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                  isDense: true,
                  labelText: s.pricePerKg('').trim(),
                  border: const OutlineInputBorder()),
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (value) => value == null ||
                      value.trim().isEmpty ||
                      _validRate(value.trim())
                  ? null
                  : s.priceInvalid,
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final changes = _fields.keys.where(_changed).toList();
    final scopeEditable = !_busy && changes.isEmpty;
    final filtered = _catalog.where((m) =>
        (m.name.toLowerCase().contains(_search) ||
            m.id.toLowerCase().contains(_search)) &&
        (!_onlyChanged || _changed(m.id.toLowerCase())));
    final grades = <String>{
      'standard',
      for (final material in _catalogSettings.values)
        ...(material['quality_grades'] as List? ?? []).cast<String>(),
    };
    final canPublish = !_busy && !_failed && changes.isNotEmpty;
    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(
              automaticallyImplyLeading: !widget.embedded,
              title: Text(s.priceManagement)),
      bottomNavigationBar: Material(
        elevation: 3,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    Text(s.priceChangedCount(changes.length)),
                    FilledButton.icon(
                      onPressed: canPublish ? _review : null,
                      icon: const Icon(Icons.fact_check_outlined),
                      label: Text(s.pricePublishBatch),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      body: Center(
          child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: PageStorage(
          bucket: _editorStorage,
          child: Form(
              key: _form,
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.all(16),
                children: [
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                      ),
                      icon: const Icon(Icons.event_outlined),
                      label: Text(s.priceEffectiveDateValue(_dateKey(_date))),
                      onPressed: !_busy
                          ? () async {
                              final date = await showDatePicker(
                                  context: context,
                                  initialDate: _date,
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime(DateTime.now().year + 2));
                              if (date != null && mounted) {
                                _date = date;
                                await _load(drafts: {
                                  for (final id in changes)
                                    id: _fields[id]!.text,
                                });
                              }
                            }
                          : null,
                    ),
                    TextButton(
                        onPressed: () =>
                            Navigator.of(context).push<void>(MaterialPageRoute(
                              builder: (_) => MarketPriceManagement(
                                  admin: true, dio: widget.dio),
                            )),
                        child: Text(s.priceReports)),
                    TextButton(
                        onPressed: () =>
                            Navigator.of(context).push<void>(MaterialPageRoute(
                              builder: (_) => MarketPriceManagement(
                                  admin: true,
                                  dio: widget.dio,
                                  startWithHistory: true),
                            )),
                        child: Text(s.priceHistory)),
                    IconButton(
                        tooltip: s.hhRefresh,
                        onPressed: scopeEditable ? _load : null,
                        icon: const Icon(Icons.refresh)),
                    if (changes.isNotEmpty)
                      TextButton(
                          onPressed: _busy ? null : _load,
                          child: Text(s.priceDiscard)),
                  ]),
                  ExpansionTile(title: Text(s.priceAdvanced), children: [
                    _scopeField(
                        s.priceMarket,
                        _locality,
                        {'ballari_general': s.hhBallari, ..._markets},
                        scopeEditable,
                        (value) => _locality = value),
                    _scopeField(
                        s.priceGrade,
                        _grade,
                        {for (final grade in grades) grade: grade},
                        scopeEditable,
                        (value) => _grade = value),
                    _scopeField(
                        s.priceStage,
                        _stage,
                        {
                          for (final stage in [
                            'household_buying',
                            'trader_buying',
                            'trader_selling'
                          ])
                            stage: _stageLabel(s, stage),
                        },
                        scopeEditable,
                        (value) => _stage = value),
                  ]),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 360,
                        child: TextField(
                          decoration: InputDecoration(
                            hintText: s.priceSearchMaterials,
                            prefixIcon: const Icon(Icons.search),
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                          onChanged: (value) => setState(
                            () => _search = value.trim().toLowerCase(),
                          ),
                        ),
                      ),
                      FilterChip(
                        label: Text(s.priceOnlyChanged),
                        selected: _onlyChanged,
                        onSelected: (value) =>
                            setState(() => _onlyChanged = value),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_busy) const LinearProgressIndicator(),
                  if (_failed) Text(s.adminFailure),
                  if (filtered.isEmpty) Text(s.adminEmpty),
                  for (final category in ScrapMaterialCategory.values)
                    if (filtered.any((m) => m.category == category))
                      Card(
                          key: ValueKey(category),
                          child: ExpansionTile(
                            // PageStorageKey would also key the rate field's scroll
                            // position, which stores a double instead of a bool.
                            initiallyExpanded:
                                _expandedCategories.contains(category),
                            onExpansionChanged: (expanded) {
                              if (expanded) {
                                _expandedCategories.add(category);
                              } else {
                                _expandedCategories.remove(category);
                              }
                            },
                            expansionAnimationStyle: const AnimationStyle(
                              duration: Duration(milliseconds: 180),
                              curve: Curves.easeInOut,
                            ),
                            title: Text(bookingCategoryLabel(s, category)),
                            children: [
                              for (final material in filtered
                                  .where((m) => m.category == category))
                                _row(s, material)
                            ],
                          )),
                ],
              )),
        ),
      )),
    );
  }
}
