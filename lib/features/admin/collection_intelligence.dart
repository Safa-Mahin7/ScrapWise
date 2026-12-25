import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/network/api_client.dart';
import '../../l10n/app_localizations.dart';
import '../household/household_strings.dart';
import '../household/models/scrap_material.dart';
import '../maps/collection_map.dart';
import 'forecast_workspace.dart';

enum _Layer { demand, clusters, forecast }

class CollectionIntelligence extends StatefulWidget {
  const CollectionIntelligence(
      {super.key,
      required this.canViewClusters,
      this.dio,
      this.embedded = false,
      this.preview = false});

  final bool canViewClusters;
  final bool embedded;
  final bool preview;
  final Dio? dio;

  @override
  State<CollectionIntelligence> createState() => _CollectionIntelligenceState();
}

class _CollectionIntelligenceState extends State<CollectionIntelligence> {
  late final _dio = widget.dio ?? ApiClient.instance.dio;
  _Layer _layer = _Layer.demand;
  DateTime? _date;
  String? _slot;
  String? _locality;
  bool _running = false;
  late final _localities =
      _dio.get<Map<String, dynamic>>('/api/platform/localities');
  late var _rows = _load();

  static const _density = [
    Color(0xff397568),
    Color(0xff845916),
    Color(0xff932e49)
  ];
  static const _clusters = [
    Color(0xff006c61),
    Color(0xff9d3f00),
    Color(0xff5146a8),
    Color(0xffa12a70),
    Color(0xff25619d),
    Color(0xff6e6212),
  ];
  static const _noise = Color(0xffa63738);
  static const _unclustered = Color(0xff586473);

  Future<Map<String, dynamic>> _load() async {
    final path = switch (_layer) {
      _Layer.demand => '/api/pickups/heatmap',
      _Layer.clusters => '/api/platform/intelligence/clusters',
      _Layer.forecast => '/api/forecast',
    };
    final response =
        await _dio.get<Map<String, dynamic>>(path, queryParameters: {
      if (_layer != _Layer.forecast && _locality != null)
        'locality_id': _locality,
      if (_layer == _Layer.demand) ...{
        if (_date != null)
          'pickup_date': _date!.toIso8601String().split('T').first,
        if (_slot != null) 'time_slot': _slot,
      },
    });
    return response.data!;
  }

  void _refresh() => setState(() => _rows = _load());

  Future<void> _runCluster() async {
    final s = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.collectionRunCluster),
        content: Text(s.collectionRunClusterConfirm),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(s.collectionRunCluster)),
        ],
      ),
    );
    if (!mounted || confirmed != true || _running) return;
    setState(() => _running = true);
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/api/pickups/cluster',
        data: <String, dynamic>{},
      );
      if (!mounted) return;
      _refresh();

      final clusters = response.data?['clusters'] as List? ?? [];

      double original = 0;
      double optimized = 0;

      for (final cluster in clusters) {
        original += (cluster['original_distance_km'] as num?)
            ?.toDouble() ?? 0;
        optimized += (cluster['optimized_distance_km'] as num?)
            ?.toDouble() ?? 0;
      }

      final saving = original > 0
          ? (original - optimized) / original * 100
          : 0.0;

      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Smart Pickup Optimization'),
          content: Text([
            'Clusters generated: ${clusters.length}',
            'Original distance: ${original.toStringAsFixed(2)} km',
            'Optimized distance: ${optimized.toStringAsFixed(2)} km',
            'Estimated reduction: ${saving.toStringAsFixed(2)}%',
            'Straight-line estimates, not actual road distances.',
          ].join('\n\n')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.adminFailure)));
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  List<Map<String, dynamic>> _list(Map<String, dynamic> data, String key) =>
      ((data[key] as List?) ?? const []).cast<Map<String, dynamic>>();

  List<CollectionMapPoint> _densityPoints(AppLocalizations s,
      List<Map<String, dynamic>> rows, Map<String, String> names) {
    // A fixed geographic grid near Ballari. Degrees are sized for roughly 250 m
    // at the city's latitude and stay fixed across filters and zoom levels.
    const latStep = 250 / 111320;
    const lonStep = 250 / 107450;
    final cells = <(int, int), List<Map<String, dynamic>>>{};
    for (final row in rows) {
      final lat = row['latitude'] as num;
      final lon = row['longitude'] as num;
      final key = ((lat / latStep).floor(), (lon / lonStep).floor());
      cells.putIfAbsent(key, () => []).add(row);
    }
    return [
      for (final entry in cells.entries)
        _densityPoint(s, entry.value, names, entry.key.$1 * latStep,
            entry.key.$2 * lonStep, latStep, lonStep),
    ];
  }

  CollectionMapPoint _densityPoint(
      AppLocalizations s,
      List<Map<String, dynamic>> rows,
      Map<String, String> names,
      double south,
      double west,
      double latStep,
      double lonStep) {
    final localities = rows
        .map((row) => row['locality_id']?.toString())
        .whereType<String>()
        .map((key) => names[key] ?? key)
        .toSet();
    final materials = rows
        .expand((row) => (row['materials'] as List?) ?? const [])
        .map((value) => bookingMaterialLabel(value.toString()))
        .toSet();
    return CollectionMapPoint(
      LatLng(south + latStep / 2, west + lonStep / 2),
      [
        s.collectionDemandCount(rows.length.toString()),
        localities.join(', '),
        materials.join(', ')
      ].where((x) => x.isNotEmpty).join('\n'),
      color: _density[rows.length == 1
          ? 0
          : rows.length < 4
              ? 1
              : 2],
      count: rows.length,
      cell: [
        LatLng(south, west),
        LatLng(south + latStep, west),
        LatLng(south + latStep, west + lonStep),
        LatLng(south, west + lonStep)
      ],
    );
  }

  Widget _legend(Color color, String label, [IconData icon = Icons.circle]) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 5),
        Text(label),
      ]);

  Widget _counts(String title, Map entries, String Function(String) label) {
    final rows = entries.entries.toList()
      ..sort((a, b) => (b.value as num).compareTo(a.value as num));
    return Card(
        child: ExpansionTile(
      title: Text(title),
      initiallyExpanded: true,
      children: [
        for (final row in rows)
          ListTile(
              dense: true,
              title: Text(label(row.key.toString())),
              trailing: Text(row.value.toString())),
      ],
    ));
  }

  Widget _geometry(BuildContext context, Map<String, dynamic> data,
      Map<String, String> names, bool loading, bool failed) {
    final s = AppLocalizations.of(context);
    final demand = _layer == _Layer.demand;
    final rows = _list(data, demand ? 'heatmap_points' : 'points');
    final summaries = _list(data, 'clusters');
    final colors = <String, Color>{
      for (final (index, row) in summaries.indexed)
        row['cluster_id'] as String: _clusters[index % _clusters.length],
    };
    final points = demand
        ? _densityPoints(s, rows, names)
        : [
            for (final row in rows)
              CollectionMapPoint(
                LatLng((row['latitude'] as num).toDouble(),
                    (row['longitude'] as num).toDouble()),
                [
                  switch (row['status']) {
                    'noise' => s.intelNoise,
                    'clustered' => row['cluster_id'].toString(),
                    _ => s.intelUnclustered,
                  },
                  names[row['locality_id']] ?? row['locality_id']?.toString(),
                  row['preferred_date']?.toString(),
                  if (row['preferred_time_slot'] case final String slot)
                    pickupTimeSlot(context, slot),
                  ((row['materials'] as List?) ?? const [])
                      .map((value) => bookingMaterialLabel(value.toString()))
                      .join(', '),
                ].whereType<String>().join('\n'),
                color: switch (row['status']) {
                  'noise' => _noise,
                  'clustered' => colors[row['cluster_id']] ?? _clusters.first,
                  _ => _unclustered,
                },
                marker: switch (row['status']) {
                  'noise' => Icons.close,
                  'clustered' => Icons.circle,
                  _ => Icons.circle_outlined,
                },
              ),
          ];
    final parameters = data['parameters'] as Map?;
    final labels = demand
        ? <String, Object>{
            s.adminPendingPickups: data['matching_request_count'] ??
                data['request_count'] ??
                rows.length,
            s.intelEligible: rows.length,
            s.intelInvalid: data['invalid_coordinate_records'] ?? 0,
          }
        : <String, Object>{
            s.collectionClusters: data['count'] ?? 0,
            s.intelEligible: data['eligible_point_count'] ?? rows.length,
            s.intelNoise: data['noise_count'] ?? 0,
            s.intelUnclustered: data['unclustered_count'] ?? 0,
            s.intelInvalid: data['invalid_coordinate_records'] ?? 0,
          };
    final map = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
          height: widget.preview ? 345 : 430,
          child: CollectionMap(pickups: const [], points: points)),
      const SizedBox(height: 10),
      if (demand) Text(s.intelGridLegend),
      Wrap(
          spacing: 16,
          runSpacing: 6,
          children: demand
              ? [
                  _legend(_density[0], '1'),
                  _legend(_density[1], '2–3'),
                  _legend(_density[2], '≥4'),
                ]
              : [
                  _legend(_clusters.first, s.collectionClusters),
                  _legend(_noise, s.intelNoise, Icons.close),
                  _legend(
                      _unclustered, s.intelUnclustered, Icons.circle_outlined),
                ]),
      if (!loading && !failed && (demand ? rows.isEmpty : summaries.isEmpty))
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(demand
              ? s.intelNoMappedDemand
              : data['clustering_run_id'] == null
                  ? s.intelNoRun
                  : rows.isEmpty
                      ? s.intelNoEligible
                      : s.intelNoCluster),
        ),
    ]);
    final details = Column(children: [
      if (demand) ...[
        _counts(s.hhLocality, data['locality_counts'] as Map? ?? {},
            (id) => names[id] ?? id),
        _counts(s.intelMaterialDemand, data['material_counts'] as Map? ?? {},
            bookingMaterialLabel),
      ] else ...[
        Card(
            child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(children: [
                  Text(parameters == null
                      ? s.intelParametersUnavailable
                      : 'ε ${parameters['eps_metres']} m · minPts ${parameters['min_samples']}'),
                  if (data['clustered_at'] case final String stamp)
                    Text(s.collectionRefreshed(DateTime.parse(stamp)
                        .toLocal()
                        .toString()
                        .split('.')
                        .first)),
                ]))),
        for (final row in summaries)
          Card(
              child: ExpansionTile(
            leading: Icon(Icons.circle, color: colors[row['cluster_id']]),
            title: Text(row['cluster_id'].toString()),
            subtitle: Text(
                s.collectionDemandCount(row['visible_members'].toString())),
            children: [
              ListTile(
                  dense: true,
                  title: Text(names[row['locality_id']] ??
                      row['locality_id']?.toString() ??
                      ''),
                  subtitle: Text([
                    row['preferred_date'],
                    row['preferred_time_slot'],
                    ((row['compatible_materials'] as List?) ?? const [])
                        .map((value) => bookingMaterialLabel(value.toString()))
                        .join(', '),
                    if (row['number_of_requests'] case final num size)
                      s.intelRunSize(size.toString()),
                  ].whereType<String>().join(' · '))),
              if (row['original_distance_km'] is num &&
                  row['optimized_distance_km'] is num &&
                  row['distance_type'] == 'straight_line_estimate')
                ListTile(
                  dense: true,
                  title: const Text('Last run: route estimate'),
                  subtitle: Text(
                    "${(row['original_distance_km'] as num).toStringAsFixed(2)} km → "
                    "${(row['optimized_distance_km'] as num).toStringAsFixed(2)} km"
                    " · ${row['distance_reduction_percent']}% estimated reduction"
                    "\nStraight-line estimate; priority: ${row['priority']}",
                  ),
                ),
            ],
          )),
      ],
    ]);
    if (widget.preview) return map;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      intelligenceMetrics(context, labels),
      const SizedBox(height: 12),
      LayoutBuilder(
          builder: (context, bounds) => bounds.maxWidth >= 900
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 7, child: map),
                  const SizedBox(width: 16),
                  Expanded(flex: 3, child: details),
                ])
              : Column(children: [map, const SizedBox(height: 12), details])),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final material = MaterialLocalizations.of(context);
    if (widget.preview) {
      return FutureBuilder(
          future: _rows,
          builder: (context, snapshot) => _geometry(
              context,
              snapshot.data ?? const {},
              const {},
              snapshot.connectionState != ConnectionState.done,
              snapshot.hasError));
    }
    final body = FutureBuilder(
        future: _localities,
        builder: (context, snapshot) {
          final names = <String, String>{
            for (final item
                in (snapshot.data?.data?['localities'] as List? ?? const []))
              item['locality_id'] as String: item['locality_name'] as String,
          };
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (widget.embedded)
                Text(s.collectionIntelligence,
                    style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 10),
              Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final entry in {
                      _Layer.demand: s.collectionDemand,
                      if (widget.canViewClusters)
                        _Layer.clusters: s.collectionClusters,
                      _Layer.forecast: s.intelForecast,
                    }.entries)
                      ChoiceChip(
                          label: Text(entry.value),
                          selected: _layer == entry.key,
                          onSelected: (_) {
                            if (_layer == entry.key || _running) return;
                            setState(() {
                              _layer = entry.key;
                              _rows = _load();
                            });
                          }),
                    IconButton(
                        onPressed: _running ? null : _refresh,
                        tooltip: s.hhRefresh,
                        icon: const Icon(Icons.refresh)),
                    if (_layer == _Layer.clusters)
                      OutlinedButton.icon(
                          onPressed: _running ? null : _runCluster,
                          icon: const Icon(Icons.hub_outlined),
                          label: Text(s.collectionRunCluster)),
                  ]),
              if (_layer != _Layer.forecast)
                Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      DropdownButton<String>(
                          value: names.containsKey(_locality) ? _locality : '',
                          items: [
                            DropdownMenuItem(
                                value: '', child: Text(s.hhLocality)),
                            for (final entry in names.entries)
                              DropdownMenuItem(
                                  value: entry.key, child: Text(entry.value))
                          ],
                          onChanged: (value) {
                            _locality = value == '' ? null : value;
                            _refresh();
                          }),
                      if (_layer == _Layer.demand) ...[
                        DropdownButton<String>(
                            value: _slot ?? '',
                            items: [
                              DropdownMenuItem(
                                  value: '', child: Text(s.collectionAllSlots)),
                              for (final value in [
                                'morning',
                                'afternoon',
                                'evening'
                              ])
                                DropdownMenuItem(
                                    value: value,
                                    child:
                                        Text(pickupTimeSlot(context, value))),
                            ],
                            onChanged: (value) {
                              _slot = value == '' ? null : value;
                              _refresh();
                            }),
                        OutlinedButton(
                            onPressed: () async {
                              final date = await showDatePicker(
                                  context: context,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(DateTime.now().year + 2),
                                  initialDate: _date ?? DateTime.now());
                              if (date == null || !mounted) return;
                              _date = date;
                              _refresh();
                            },
                            child: Text(_date == null
                                ? material.dateInputLabel
                                : material.formatCompactDate(_date!))),
                        if (_date != null)
                          IconButton(
                              onPressed: () {
                                _date = null;
                                _refresh();
                              },
                              tooltip: material.deleteButtonTooltip,
                              icon: const Icon(Icons.clear)),
                      ],
                    ]),
              const SizedBox(height: 10),
              FutureBuilder(
                  key: ValueKey(_layer),
                  future: _rows,
                  builder: (context, snapshot) {
                    final waiting =
                        snapshot.connectionState != ConnectionState.done;
                    final data = snapshot.data ?? const <String, dynamic>{};
                    return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                              height: 4,
                              child: waiting || _running
                                  ? const LinearProgressIndicator()
                                  : null),
                          if (snapshot.hasError) Text(s.adminFailure),
                          if (_layer == _Layer.forecast) ...[
                            const SizedBox(
                                height: 355, child: CollectionMap(pickups: [])),
                            Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                child:
                                    Text(s.collectionForecastMapUnavailable)),
                            if (snapshot.hasData) ForecastWorkspace(data: data),
                          ] else
                            _geometry(context, data, names, waiting,
                                snapshot.hasError),
                        ]);
                  }),
            ],
          );
        });
    return widget.embedded
        ? body
        : Scaffold(
            appBar: AppBar(title: Text(s.collectionIntelligence)), body: body);
  }
}
