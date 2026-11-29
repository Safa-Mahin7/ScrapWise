import 'dart:math' as math;
import '../admin/admin_analytics.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../l10n/app_localizations.dart';
import '../household/models/scrap_material.dart';

class MarketPriceManagement extends StatefulWidget {
  const MarketPriceManagement(
      {super.key,
      required this.admin,
      this.dio,
      this.startWithHistory = false,
      this.analyticsOnly = false,
      this.embedded = false});

  final bool admin;
  final bool startWithHistory;
  final bool analyticsOnly;
  final bool embedded;

  static Future<void> show(BuildContext context, {required bool admin}) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => MarketPriceManagement(admin: admin),
        ),
      );

  final Dio? dio;

  @override
  State<MarketPriceManagement> createState() => _MarketPriceManagementState();
}

class _MarketPriceManagementState extends State<MarketPriceManagement> {
  late final _dio = widget.dio ?? ApiClient.instance.dio;
  late bool _history = widget.startWithHistory;
  String _historyMaterial = ScrapMaterial.standardMaterials.first.id;
  String? _historySeries;
  DateTimeRange? _historyDates;
  bool _busy = false;
  int _offset = 0;
  late Future<List<Map<String, dynamic>>> _rows = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final path = _history
        ? 'history'
        : widget.analyticsOnly
            ? 'published'
            : widget.admin
                ? 'submissions'
                : 'my-reports';
    final result = await _dio.get<Map<String, dynamic>>(
      '/api/prices/$path',
      queryParameters: {
        'limit': 25,
        'offset': _offset,
        if (_history) 'material_id': _historyMaterial,
        if (_history && _historyDates != null) ...{
          'start_date': _historyDates!.start.toIso8601String().split('T').first,
          'end_date': _historyDates!.end.toIso8601String().split('T').first,
        },
        if (path == 'submissions') 'status': 'pending',
      },
    );
    return (result.data![path == 'published' ? 'prices' : 'items'] as List)
        .cast<Map<String, dynamic>>();
  }

  Future<void> _write(String path, [Map<String, dynamic>? data]) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _dio.post<void>('/api/prices/$path', data: data);
      if (mounted) setState(() => _rows = _load());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).adminFailure)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit({String? action, String? priceId}) async {
    final s = AppLocalizations.of(context);
    final values = <String, String>{};
    final form = GlobalKey<FormState>();
    var stage = 'trader_buying';
    final catalog = <String, List<String>>{};
    final markets = <String, String>{'ballari_general': s.hhBallari};
    final materialLabels = <String, String>{};
    if (action == null) {
      try {
        final results = await Future.wait([
          _dio.get<Map<String, dynamic>>('/api/platform/materials'),
          _dio.get<Map<String, dynamic>>('/api/platform/localities'),
        ]);
        for (final row in results[0].data!['materials'] as List) {
          final id = row['material_id'] as String;
          materialLabels[id] = row['label'] as String;
          catalog[id] = (row['quality_grades'] as List).cast<String>();
        }
        for (final row in results[1].data!['localities'] as List) {
          if (row['active'] == true) {
            markets[row['locality_id'] as String] =
                row['locality_name'] as String;
          }
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(s.adminFailure)),
          );
        }
        return;
      }
    }
    if (!mounted) return;
    String? materialId;
    String? qualityGrade;
    var localityId = 'ballari_general';
    final input = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(action == 'reject' ? s.adminReason : s.priceRecord),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Form(
                key: form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (action == null) ...[
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        decoration:
                            InputDecoration(labelText: s.hhMaterialsStep),
                        items: materialLabels.entries
                            .map((entry) => DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(entry.value),
                                ))
                            .toList(),
                        validator: (value) =>
                            value == null ? s.priceInvalid : null,
                        onChanged: (value) => update(() {
                          materialId = value;
                          qualityGrade = catalog[value]?.firstOrNull;
                        }),
                      ),
                      if (materialId != null)
                        DropdownButtonFormField<String>(
                          key: ValueKey(materialId),
                          initialValue: qualityGrade,
                          decoration: InputDecoration(labelText: s.priceGrade),
                          items: catalog[materialId]!
                              .map((grade) => DropdownMenuItem(
                                    value: grade,
                                    child: Text(grade),
                                  ))
                              .toList(),
                          onChanged: (value) => qualityGrade = value,
                        ),
                      DropdownButtonFormField<String>(
                        initialValue: localityId,
                        isExpanded: true,
                        decoration: InputDecoration(labelText: s.priceMarket),
                        items: markets.entries
                            .map((entry) => DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(entry.value),
                                ))
                            .toList(),
                        onChanged: (value) => localityId = value!,
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: stage,
                        isExpanded: true,
                        items: {
                          'household_buying': s.priceHouseholdBuying,
                          'trader_buying': s.priceTraderBuying,
                          'trader_selling': s.priceTraderSelling,
                        }
                            .entries
                            .map((entry) => DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(entry.value),
                                ))
                            .toList(),
                        onChanged: (value) => stage = value!,
                      ),
                      _field(values, 'source_name', s.priceSource),
                      _field(values, 'source_reference', s.priceEvidence,
                          optional: true),
                      _field(values, 'observed_at', s.priceObserved,
                          initial: DateTime.now().toUtc().toIso8601String()),
                    ],
                    if (action != 'reject')
                      _field(values, 'rate', s.pricePerKg(''), numeric: true),
                    if (action != null) _field(values, 'reason', s.priceReason),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () {
                if (!form.currentState!.validate()) return;
                form.currentState!.save();
                final rate = values.remove('rate');
                Navigator.pop(context, <String, dynamic>{
                  ...values,
                  if (action == null) ...{
                    'market_stage': stage,
                    'material_id': materialId,
                    'quality_grade': qualityGrade,
                    'locality_id': localityId,
                  },
                  if (rate != null)
                    (action == 'correct' ? 'new_rate_per_kg' : 'rate_per_kg'):
                        double.parse(rate),
                });
              },
              child: Text(MaterialLocalizations.of(context).okButtonLabel),
            ),
          ],
        ),
      ),
    );
    if (input == null || !mounted) return;
    final path = switch (action) {
      'reject' => 'submissions/$priceId/reject',
      'correct' => 'corrections/$priceId',
      _ => 'report',
    };
    await _write(path, input);
  }

  Widget _field(Map<String, String> values, String key, String label,
      {String? initial, bool numeric = false, bool optional = false}) {
    return TextFormField(
      initialValue: initial,
      decoration: InputDecoration(labelText: label),
      keyboardType:
          numeric ? const TextInputType.numberWithOptions(decimal: true) : null,
      validator: (raw) {
        final value = raw?.trim() ?? '';
        if (optional && value.isEmpty) return null;
        final number = double.tryParse(value);
        if (value.isEmpty ||
            (numeric && (number == null || !number.isFinite || number <= 0))) {
          return AppLocalizations.of(context).priceInvalid;
        }
        return null;
      },
      onSaved: (value) {
        final text = value!.trim();
        if (text.isNotEmpty) values[key] = text;
      },
    );
  }

  Widget _historyChart(AppLocalizations s, List<Map<String, dynamic>> rows) {
    String series(Map<String, dynamic> row) =>
        "${row['market_stage']}|${row['locality_id']}|${row['quality_grade']}";
    final seriesRows = <String, Map<String, dynamic>>{
      for (final row in rows) series(row): row,
    };
    final selected = seriesRows.containsKey(_historySeries)
        ? _historySeries!
        : seriesRows.keys.first;
    final byDate = <String, num>{};
    for (final row in rows.where((item) => series(item) == selected)) {
      byDate.putIfAbsent(
          row['effective_date'] as String, () => row['rate_per_kg'] as num);
    }
    final dates = byDate.keys.toList()..sort();
    final maxRate = byDate.values.reduce((a, b) => a > b ? a : b);
    final values = [for (final date in dates) byDate[date]!.toDouble()];
    final mean = values.reduce((a, b) => a + b) / values.length;
    final change = (values.last - values.first) / values.first * 100;
    final deviation = math.sqrt(values.fold<double>(
            0, (sum, rate) => sum + math.pow(rate - mean, 2).toDouble()) /
        values.length);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          DropdownButton<String>(
            value: selected,
            isExpanded: true,
            items: [
              for (final entry in seriesRows.entries)
                DropdownMenuItem(
                  value: entry.key,
                  child: Text([
                    switch (entry.value['market_stage']) {
                      'trader_buying' => s.priceTraderBuying,
                      'trader_selling' => s.priceTraderSelling,
                      _ => s.priceHouseholdBuying,
                    },
                    entry.value['locality_id'],
                    entry.value['quality_grade'],
                  ].join(' · ')),
                ),
            ],
            onChanged: (value) => setState(() => _historySeries = value),
          ),
          if (values.length >= 2) ...[
            Wrap(spacing: 20, children: [
              Text("${s.commandChange} ${change.toStringAsFixed(1)}%"),
              Text(
                  "${s.commandVolatility} (σ) ${s.pricePerKg(deviation.toStringAsFixed(2))}"),
            ]),
            AdminPlot(
                title: s.priceHistory,
                line: true,
                xLabel: "${dates.first} – ${dates.last}",
                points: [
                  for (final (i, date) in dates.indexed)
                    Offset(
                        DateTime.parse(date).millisecondsSinceEpoch.toDouble(),
                        values[i]),
                ]),
          ],
          for (final date in dates)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                SizedBox(width: 86, child: Text(date)),
                Expanded(
                    child: LinearProgressIndicator(
                        value: byDate[date]! / maxRate)),
                const SizedBox(width: 8),
                Text(s.pricePerKg(byDate[date]!.toStringAsFixed(2))),
              ]),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
          automaticallyImplyLeading: !widget.embedded,
          title: Text(widget.analyticsOnly
              ? s.priceMarketIntelligence
              : s.priceManagement)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  if (!widget.admin)
                    FilledButton(
                      onPressed: _busy ? null : () => _edit(),
                      child: Text(s.priceRecord),
                    ),
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _history = !_history;
                              _offset = 0;
                              _rows = _load();
                            }),
                    child: Text(_history
                        ? (widget.analyticsOnly ? s.hhPrices : s.priceReports)
                        : s.priceHistory),
                  ),
                  if (_history)
                    TextButton.icon(
                        icon: const Icon(Icons.date_range_outlined),
                        label: Text(_historyDates == null
                            ? s.adminDate
                            : "${MaterialLocalizations.of(context).formatCompactDate(_historyDates!.start)} ? ${MaterialLocalizations.of(context).formatCompactDate(_historyDates!.end)}"),
                        onPressed: () async {
                          final range = await showDateRangePicker(
                              context: context,
                              firstDate: DateTime(2000),
                              lastDate: DateTime(DateTime.now().year + 2),
                              initialDateRange: _historyDates);
                          if (!mounted || range == null) return;
                          setState(() {
                            _historyDates = range;
                            _offset = 0;
                            _rows = _load();
                          });
                        }),
                  if (_history && _historyDates != null)
                    IconButton(
                        tooltip: MaterialLocalizations.of(context)
                            .deleteButtonTooltip,
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() {
                              _historyDates = null;
                              _offset = 0;
                              _rows = _load();
                            })),
                  IconButton(
                    tooltip: s.hhRefresh,
                    onPressed:
                        _busy ? null : () => setState(() => _rows = _load()),
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(_history ? s.priceHistory : s.priceReports,
                  style: Theme.of(context).textTheme.titleLarge),
              if (_history)
                DropdownButtonFormField<String>(
                  initialValue: _historyMaterial,
                  decoration: InputDecoration(labelText: s.hhMaterialsStep),
                  items: [
                    for (final material in ScrapMaterial.standardMaterials)
                      DropdownMenuItem(
                          value: material.id, child: Text(material.name)),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() {
                      _historyMaterial = value;
                      _historySeries = null;
                      _offset = 0;
                      _rows = _load();
                    });
                  },
                ),
              FutureBuilder(
                future: _rows,
                builder: (context, snapshot) {
                  if (_busy ||
                      snapshot.connectionState != ConnectionState.done) {
                    return const LinearProgressIndicator();
                  }
                  final rows = snapshot.data;
                  if (rows == null) return Text(s.adminFailure);
                  if (rows.isEmpty && _offset == 0) return Text(s.adminEmpty);
                  return Column(children: [
                    if (_history && rows.isNotEmpty) _historyChart(s, rows),
                    for (final row in rows)
                      Card(
                          child: ListTile(
                        title: Text(
                            "${row['material_id']} · ${s.pricePerKg(row['rate_per_kg'].toString())}"),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text([
                              row['locality_id'],
                              row['quality_grade'],
                              row['source_name'],
                              row['source_reference'],
                              row['observed_at'],
                              row['effective_date'],
                              row['verification_status'],
                              row['rejection_reason'],
                            ].whereType<String>().join(' · ')),
                            if (widget.admin && !widget.analyticsOnly)
                              Wrap(children: [
                                if (_history)
                                  TextButton(
                                    onPressed: () => _edit(
                                        action: 'correct',
                                        priceId: row['price_id'] as String),
                                    child: Text(s.priceCorrect),
                                  )
                                else ...[
                                  TextButton(
                                    onPressed: () => _write(
                                        "submissions/${row['price_id']}/approve"),
                                    child: Text(s.priceApprove),
                                  ),
                                  TextButton(
                                    onPressed: () => _edit(
                                        action: 'reject',
                                        priceId: row['price_id'] as String),
                                    child: Text(s.priceReject),
                                  ),
                                ],
                              ]),
                          ],
                        ),
                      )),
                    Row(children: [
                      IconButton(
                        tooltip: MaterialLocalizations.of(context)
                            .previousPageTooltip,
                        onPressed: _offset == 0
                            ? null
                            : () => setState(() {
                                  _offset -= 25;
                                  _rows = _load();
                                }),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      IconButton(
                        tooltip:
                            MaterialLocalizations.of(context).nextPageTooltip,
                        onPressed: rows.length < 25
                            ? null
                            : () => setState(() {
                                  _offset += 25;
                                  _rows = _load();
                                }),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ]),
                  ]);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
