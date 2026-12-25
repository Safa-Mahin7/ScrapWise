import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import 'admin_api.dart';
import 'forecast_workspace.dart';
import 'collection_intelligence.dart';
import '../household/models/scrap_material.dart';

enum AnalyticsMode { forecast, performance, quality }

class AdminAnalytics extends StatefulWidget {
  const AdminAnalytics(
      {super.key,
      required this.api,
      required this.mode,
      this.canViewClusters = false});
  final AdminApi api;
  final AnalyticsMode mode;
  final bool canViewClusters;

  @override
  State<AdminAnalytics> createState() => _AdminAnalyticsState();
}

class _AdminAnalyticsState extends State<AdminAnalytics> {
  late var _data = _load();

  Future<Map<String, dynamic>> _load() async {
    switch (widget.mode) {
      case AnalyticsMode.forecast:
        return (await widget.api.dio.get<Map<String, dynamic>>('/api/forecast'))
            .data!;
      case AnalyticsMode.quality:
        return widget.api.readPlatform('intelligence/quality');
      case AnalyticsMode.performance:
        final evaluation =
            await widget.api.readPlatform('intelligence/evaluation');
        if (!widget.canViewClusters) return evaluation;
        try {
          final clusters =
              await widget.api.readPlatform('intelligence/clusters');
          return {...evaluation, 'clustering': clusters};
        } catch (_) {
          return evaluation;
        }
    }
  }

  Widget _performance(
      BuildContext context, AppLocalizations s, Map<String, dynamic> data) {
    final chart = (data['points'] as List? ?? const [])
        .map((row) => Offset((row['actual'] as num).toDouble(),
            (row['predicted'] as num).toDouble()))
        .toList();
    final clusterData = data['clustering'] as Map?;
    final metrics = data['metrics'] as Map? ?? {};
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (data['available'] != true)
        Card(
            child: ListTile(
                leading: const Icon(Icons.science_outlined),
                title: Text(s.adminEmpty)))
      else ...[
        if (data['model'] case final String model)
          Text(
            '$model - Synthetic prototype evaluation',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        Text(
            "${data['start']} ? ${data['end']} ? ${(data['sources'] as List).join(', ')}"),
        const SizedBox(height: 10),
        intelligenceMetrics(context, {
          for (final metric in metrics.entries)
            metric.key.toString(): metric.key == 'R2'
                ? metric.value
                : s.collectionWeightValue(metric.value.toString()),
          s.commandBias: s.collectionWeightValue(
              (data['bias_kg'] as num).toStringAsFixed(2)),
          s.commandSample: data['sample_size'] as int,
        }),
        if (data['target_matches_current_actual_percentage'] == 100)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(s.commandTargetCaveat)),
        if (chart.isNotEmpty)
          LayoutBuilder(builder: (context, bounds) {
            final cards = [
              AdminPlot(
                  title: s.commandActualPredicted,
                  points: chart,
                  comparison: true,
                  xLabel: s.commandActualKg,
                  yLabel: s.commandPredictedKg),
              AdminPlot(
                  title: s.commandResiduals,
                  points: [
                    for (final point in chart)
                      Offset(point.dx, point.dy - point.dx)
                  ],
                  xLabel: s.commandActualKg,
                  yLabel: s.commandResidualKg),
            ];
            return bounds.maxWidth > 760
                ? Row(children: [
                    Expanded(child: cards[0]),
                    Expanded(child: cards[1])
                  ])
                : Column(children: cards);
          }),
      ],
      if (clusterData != null) ...[
        const SizedBox(height: 16),
        Text(s.collectionClusters,
            style: Theme.of(context).textTheme.titleLarge),
        intelligenceMetrics(context, {
          if (clusterData['count'] case final num value)
            s.collectionClusters: value,
          if (clusterData['noise_count'] case final num value)
            s.intelNoise: value,
          if (clusterData['eligible_point_count'] case final num value)
            s.intelEligible: value,
        }),
        if (clusterData['parameters'] case final Map params)
          Text("? ${params['eps_metres']} m ? minPts ${params['min_samples']}"),
        AdminBars(values: {
          for (final item in clusterData['clusters'] as List? ?? [])
            item['cluster_id'].toString(): item['visible_members'] as num,
        }),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return FutureBuilder(
        future: _data,
        builder: (context, snapshot) => ListView(
              padding: const EdgeInsets.all(22),
              children: [
                Row(children: [
                  Expanded(
                      child: Text(
                          switch (widget.mode) {
                            AnalyticsMode.forecast => s.commandPredictive,
                            AnalyticsMode.performance => s.commandPerformance,
                            AnalyticsMode.quality => s.commandQuality,
                          },
                          style: Theme.of(context).textTheme.headlineSmall)),
                  IconButton(
                      tooltip: s.hhRefresh,
                      icon: const Icon(Icons.refresh),
                      onPressed: () => setState(() => _data = _load())),
                ]),
                const SizedBox(height: 12),
                if (snapshot.connectionState != ConnectionState.done)
                  const LinearProgressIndicator()
                else if (snapshot.data case final Map<String, dynamic> data)
                  switch (widget.mode) {
                    AnalyticsMode.forecast => ForecastWorkspace(data: data),
                    AnalyticsMode.performance => _performance(context, s, data),
                    AnalyticsMode.quality => intelligenceMetrics(context, {
                        for (final entry in {
                          'pickup_records': s.hhPickups,
                          'published_prices': s.priceManagement,
                          'confirmed_transactions': s.hhCompleted,
                          'missing_schedule': s.commandMissingSchedule,
                          'invalid_geography': s.intelInvalid,
                          'unverified_localities':
                              s.commandUnverifiedLocalities,
                        }.entries)
                          if (data[entry.key] case final num value)
                            entry.value: value,
                      }),
                  }
                else
                  Text(s.adminFailure),
              ],
            ));
  }
}

class AdminBars extends StatelessWidget {
  const AdminBars({super.key, required this.values});
  final Map<String, num> values;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return Text(AppLocalizations.of(context).adminEmpty);
    final max = values.values.reduce((a, b) => a > b ? a : b);
    return Column(children: [
      for (final entry in values.entries)
        Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Tooltip(
                message: '${entry.key}: ${entry.value}',
                child: Column(children: [
                  Row(children: [
                    Expanded(child: Text(entry.key)),
                    Text(entry.value.toString())
                  ]),
                  LinearProgressIndicator(
                      value: max <= 0 ? 0 : entry.value / max, minHeight: 7),
                ]))),
    ]);
  }
}

class AdminPlot extends StatelessWidget {
  const AdminPlot(
      {super.key,
      required this.title,
      required this.points,
      this.xLabel,
      this.yLabel,
      this.comparison = false,
      this.line = false});
  final String title;
  final List<Offset> points;
  final String? xLabel;
  final String? yLabel;
  final bool comparison;
  final bool line;

  @override
  Widget build(BuildContext context) => Card(
          child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          if (yLabel != null) Text(yLabel!),
          SizedBox(
              height: 160,
              width: double.infinity,
              child:
                  CustomPaint(painter: _PlotPainter(points, comparison, line))),
          if (xLabel != null) Text(xLabel!),
        ]),
      ));
}

class _PlotPainter extends CustomPainter {
  _PlotPainter(this.points, this.comparison, this.line);
  final List<Offset> points;
  final bool comparison;
  final bool line;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width < 24 || size.height < 24) return;
    final range = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    var xMin = points.map((p) => p.dx).reduce(math.min);
    var xMax = points.map((p) => p.dx).reduce(math.max);
    var yMin = points.map((p) => p.dy).reduce(math.min);
    var yMax = points.map((p) => p.dy).reduce(math.max);
    if (comparison) {
      xMin = yMin = math.min(xMin, yMin);
      xMax = yMax = math.max(xMax, yMax);
    }
    final xSpan = xMax == xMin ? 1 : xMax - xMin;
    final ySpan = yMax == yMin ? 1 : yMax - yMin;
    final grid = Paint()..color = const Color(0xffdbe4d9);
    for (var i = 0; i <= 4; i++) {
      final y = range.top + range.height * i / 4;
      canvas.drawLine(Offset(range.left, y), Offset(range.right, y), grid);
    }
    if (comparison) canvas.drawLine(range.bottomLeft, range.topRight, grid);
    final ink = Paint()
      ..color = const Color(0xcc287a52)
      ..strokeWidth = 2;
    final mapped = [
      for (final point in points)
        Offset(range.left + range.width * (point.dx - xMin) / xSpan,
            range.bottom - range.height * (point.dy - yMin) / ySpan),
    ];
    for (var i = 0; i < mapped.length; i++) {
      if (line && i > 0) canvas.drawLine(mapped[i - 1], mapped[i], ink);
      canvas.drawCircle(mapped[i], line ? 3 : 2, ink);
    }
  }

  @override
  bool shouldRepaint(_PlotPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.comparison != comparison ||
      oldDelegate.line != line;
}

class OverviewSignals extends StatefulWidget {
  const OverviewSignals(
      {super.key,
      required this.api,
      required this.hasDemand,
      required this.hasReports,
      required this.onDemand,
      required this.onPredictive,
      required this.onMarket});
  final AdminApi api;
  final bool hasDemand;
  final bool hasReports;
  final VoidCallback onDemand;
  final VoidCallback onPredictive;
  final VoidCallback onMarket;

  @override
  State<OverviewSignals> createState() => _OverviewSignalsState();
}

class _OverviewSignalsState extends State<OverviewSignals> {
  late final _data = _load();

  Future<Map<String, Map<String, dynamic>>> _load() async {
    final sources = <String, Future<Map<String, dynamic>> Function()>{
      if (widget.hasReports)
        'reports': () => widget.api.readPlatform('admin/reports'),
      if (widget.hasDemand)
        'forecast': () async =>
            (await widget.api.dio.get<Map<String, dynamic>>('/api/forecast'))
                .data!,
      'market': () async => (await widget.api.dio.get<Map<String, dynamic>>(
              '/api/prices/published',
              queryParameters: {'market_stage': 'household_buying'}))
          .data!,
    };
    final results = await Future.wait(sources.entries.map((entry) async {
      try {
        return MapEntry(entry.key, await entry.value());
      } catch (_) {
        return MapEntry(entry.key, <String, dynamic>{});
      }
    }));
    return Map.fromEntries(results);
  }

  Widget _preview(String title, Widget content, VoidCallback open) => Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextButton(onPressed: open, child: Text(title)),
                const SizedBox(height: 8),
                content,
              ],
            )),
      );

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return FutureBuilder(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator();
          }
          final data = snapshot.data ?? {};
          final reports = data['reports'] ?? {};
          final confirmed = (reports['totals'] as List?)?.firstOrNull as Map?;
          final forecast = data['forecast'] ?? {};
          final predictions = forecast['localities'] as List? ?? [];
          final rates = data['market']?['prices'] as List? ?? [];
          final summaries =
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (widget.hasDemand)
              _preview(
                  s.commandPredictive,
                  predictions.isEmpty
                      ? Text(s.adminEmpty)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                              Text(s.collectionDemo),
                              Text(
                                  "${predictions.first['forecast_week_start']} – ${predictions.first['forecast_week_end']}"),
                              AdminBars(values: {
                                for (final row in predictions.take(4))
                                  row['locality_id'].toString():
                                      row['predicted_collection_kg_next_7_days']
                                          as num
                              }),
                            ]),
                  widget.onPredictive),
            _preview(
                s.priceMarketIntelligence,
                rates.isEmpty
                    ? Text(s.priceEmpty)
                    : Column(children: [
                        for (final row in rates.take(5))
                          ListTile(
                              dense: true,
                              title: Text(bookingMaterialLabel(
                                  row['material_id'].toString())),
                              trailing: Text(s.pricePerKg(
                                  (row['rate_per_kg'] as num)
                                      .toStringAsFixed(2)))),
                      ]),
                widget.onMarket),
          ]);
          final map = _preview(
              s.commandGeospatial,
              CollectionIntelligence(
                  canViewClusters: false,
                  dio: widget.api.dio,
                  embedded: true,
                  preview: true),
              widget.onDemand);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 14),
                if (confirmed != null)
                  intelligenceMetrics(context, {
                    s.commandRecovered: s.collectionWeightValue(
                        (confirmed['weight_kg'] as num).toStringAsFixed(2)),
                    s.commandConfirmedValue:
                        "₹${(confirmed['value_inr'] as num).toStringAsFixed(2)}",
                  }),
                if (widget.hasDemand)
                  LayoutBuilder(
                      builder: (context, box) => box.maxWidth >= 780
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                  Expanded(flex: 3, child: map),
                                  Expanded(flex: 2, child: summaries),
                                ])
                          : Column(children: [map, summaries]))
                else
                  summaries,
                if (widget.hasReports)
                  Card(
                      child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.hhMaterialsStep),
                                AdminBars(values: {
                                  for (final row
                                      in reports['by_material'] as List? ?? [])
                                    bookingMaterialLabel(row['key'].toString()):
                                        row['weight_kg'] as num
                                }),
                              ]))),
              ]);
        });
  }
}

class AdminComposition extends StatefulWidget {
  const AdminComposition({super.key, required this.values});
  final Map<String, num> values;

  @override
  State<AdminComposition> createState() => _AdminCompositionState();
}

class _AdminCompositionState extends State<AdminComposition> {
  String? _selected;
  static const _palette = [
    Color(0xff287a52),
    Color(0xff236c91),
    Color(0xffa95c1a),
    Color(0xff764e9e),
    Color(0xff96455b),
    Color(0xff527444),
  ];

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final rows = widget.values.entries
        .where((entry) => entry.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (rows.isEmpty) return Text(s.adminEmpty);
    final total = rows.fold<num>(0, (sum, entry) => sum + entry.value);
    return LayoutBuilder(builder: (context, bounds) {
      final ring = SizedBox.square(
          dimension: 138,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                  child: CustomPaint(
                      painter: _RingPainter(
                [for (final row in rows) (row.value / total)],
                _palette,
                rows.indexWhere((row) => row.key == _selected),
              ))),
              Text(s.collectionWeightValue(
                  (widget.values[_selected] ?? total).toStringAsFixed(1))),
            ],
          ));
      final legend = Wrap(spacing: 5, runSpacing: 4, children: [
        for (final (index, row) in rows.indexed)
          Tooltip(
              message: s.collectionWeightValue(row.value.toStringAsFixed(2)),
              child: FilterChip(
                selected: _selected == row.key,
                avatar: Icon(Icons.circle,
                    size: 12, color: _palette[index % _palette.length]),
                label: Text(row.key),
                onSelected: (selected) =>
                    setState(() => _selected = selected ? row.key : null),
              )),
      ]);
      return bounds.maxWidth >= 520
          ? Row(children: [
              ring,
              const SizedBox(width: 18),
              Expanded(child: legend)
            ])
          : Column(children: [ring, const SizedBox(height: 8), legend]);
    });
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.parts, this.colors, this.selected);
  final List<double> parts;
  final List<Color> colors;
  final int selected;

  @override
  void paint(Canvas canvas, Size size) {
    var angle = -math.pi / 2;
    final rect = (Offset.zero & size).deflate(12);
    for (final (index, part) in parts.indexed) {
      final sweep = part * 2 * math.pi;
      final ink = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..color = colors[index % colors.length]
            .withValues(alpha: selected < 0 || selected == index ? 1 : .3);
      canvas.drawArc(rect, angle, sweep, false, ink);
      angle += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.parts != parts ||
      oldDelegate.colors != colors ||
      oldDelegate.selected != selected;
}
