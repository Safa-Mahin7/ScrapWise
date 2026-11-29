import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../household/models/scrap_material.dart';

Widget intelligenceMetrics(BuildContext context, Map<String, Object> data) =>
    Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final entry in data.entries)
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(entry.key,
                        style: Theme.of(context).textTheme.labelMedium),
                    Text(entry.value.toString(),
                        style: Theme.of(context).textTheme.headlineSmall),
                  ]),
            ),
          ),
      ],
    );

class ForecastWorkspace extends StatefulWidget {
  const ForecastWorkspace({super.key, required this.data});
  final Map<String, dynamic> data;

  @override
  State<ForecastWorkspace> createState() => _ForecastWorkspaceState();
}

class _ForecastWorkspaceState extends State<ForecastWorkspace> {
  static const _weight = 'predicted_collection_kg_next_7_days';
  bool _ascending = false;
  int _sortColumn = 1;
  String? _selectedPeriod;

  List<Map<String, dynamic>> _rows(String key) =>
      (widget.data[key] as List? ?? []).cast<Map<String, dynamic>>();
  String _period(Map<String, dynamic> row) =>
      "${row['forecast_week_start']} – ${row['forecast_week_end']}";

  Widget _bars(
      BuildContext context,
      String title,
      List<Map<String, dynamic>> data,
      String Function(Map<String, dynamic>) label) {
    final s = AppLocalizations.of(context);
    final rows = [...data]
      ..sort((a, b) => (b[_weight] as num).compareTo(a[_weight] as num));
    final maximum = rows.isEmpty ? 0 : rows.first[_weight] as num;
    return Card(
        child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        if (rows.isEmpty) Text(s.adminEmpty),
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Tooltip(
              message: s.collectionWeightValue(
                  (row[_weight] as num).toStringAsFixed(2)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(child: Text(label(row))),
                      Text(s.collectionWeightValue(
                          (row[_weight] as num).toStringAsFixed(2))),
                    ]),
                    const SizedBox(height: 3),
                    LinearProgressIndicator(
                      minHeight: 8,
                      value: maximum == 0 ? 0 : (row[_weight] as num) / maximum,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ]),
            ),
          ),
      ]),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final all = _rows('localities');
    if (all.isEmpty) return Text(s.adminEmpty);
    final periods = all.map(_period).toSet().toList()..sort();
    final period =
        periods.contains(_selectedPeriod) ? _selectedPeriod! : periods.last;
    final localities = all.where((row) => _period(row) == period).toList();
    final materials =
        _rows('materials').where((row) => _period(row) == period).toList();
    final nowIst = DateTime.now().toUtc().add(const Duration(minutes: 330));
    final today = DateTime.utc(nowIst.year, nowIst.month, nowIst.day);
    final start =
        DateTime.parse(localities.first['forecast_week_start'] as String);
    final end = DateTime.parse(localities.first['forecast_week_end'] as String);
    final ended = DateTime.utc(end.year, end.month, end.day).isBefore(today);
    final upcoming =
        DateTime.utc(start.year, start.month, start.day).isAfter(today);
    final total =
        localities.fold<num>(0, (sum, row) => sum + (row[_weight] as num));

    localities.sort((a, b) {
      final order = _sortColumn == 0
          ? (a['locality_id'] as String).compareTo(b['locality_id'] as String)
          : (a[_weight] as num).compareTo(b[_weight] as num);
      return _ascending ? order : -order;
    });

    void sort(int column, bool ascending) => setState(() {
          _sortColumn = column;
          _ascending = ascending;
        });

    final localityBars = _bars(context, s.intelLocalityForecast, localities,
        (row) => row['locality_id'].toString());
    final materialBars = _bars(context, s.intelMaterialForecast, materials,
        (row) => bookingMaterialLabel(row['material_type'].toString()));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Card(
          child: ListTile(
        leading: const Icon(Icons.science_outlined),
        title: Text(ended
            ? s.intelHistoricalForecast
            : upcoming
                ? s.intelUpcomingDemo
                : s.collectionDemo),
        subtitle: Text([
          period,
          s.collectionDemo,
          widget.data['data_source'],
          s.collectionForecastMapUnavailable,
          s.intelWeeklyOnly
        ].whereType<String>().join(' · ')),
      )),
      if (periods.length > 1)
        DropdownButton<String>(
            value: period,
            items: [
              for (final value in periods)
                DropdownMenuItem(value: value, child: Text(value))
            ],
            onChanged: (value) => setState(() => _selectedPeriod = value)),
      intelligenceMetrics(context, {
        s.intelForecastTotal: s.collectionWeightValue(total.toStringAsFixed(2)),
        s.hhLocality: localities.length,
        if (materials.isNotEmpty) s.hhMaterialsStep: materials.length,
      }),
      const SizedBox(height: 12),
      LayoutBuilder(
          builder: (context, box) => box.maxWidth >= 720
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: localityBars),
                  const SizedBox(width: 12),
                  Expanded(child: materialBars),
                ])
              : Column(children: [localityBars, materialBars])),
      Card(
          child: ExpansionTile(
        title: Text(s.intelForecastTable),
        initiallyExpanded: true,
        children: [
          SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                sortColumnIndex: _sortColumn,
                sortAscending: _ascending,
                columns: [
                  DataColumn(label: Text(s.hhLocality), onSort: sort),
                  DataColumn(
                      label: Text(s.intelForecastTotal),
                      numeric: true,
                      onSort: sort),
                ],
                rows: [
                  for (final row in localities)
                    DataRow(cells: [
                      DataCell(Text(row['locality_id'].toString())),
                      DataCell(Text(s.collectionWeightValue(
                          (row[_weight] as num).toStringAsFixed(2)))),
                    ]),
                ],
              )),
        ],
      )),
    ]);
  }
}
