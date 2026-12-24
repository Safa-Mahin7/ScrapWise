import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/network/api_client.dart';
import '../../../l10n/app_localizations.dart';
import '../../household/household_strings.dart';
import '../../household/services/household_api_service.dart';
import '../../maps/collection_map.dart';

class TraderOpportunities extends StatefulWidget {
  const TraderOpportunities({super.key});

  @override
  State<TraderOpportunities> createState() => _TraderOpportunitiesState();
}

class _TraderOpportunitiesState extends State<TraderOpportunities> {
  final _dio = ApiClient.instance.dio;
  int _offset = 0;
  bool _assigning = false;
  late var _data = _load();

  Future<List<List<Map<String, dynamic>>>> _load() async {
    final inputs = await Future.wait([
      _dio.get<Map<String, dynamic>>('/api/platform/trader/opportunities',
          queryParameters: {'offset': _offset, 'limit': 25}),
      _dio.get<Map<String, dynamic>>('/api/platform/trader/collectors'),
      _dio.get<Map<String, dynamic>>('/api/platform/localities'),
    ]);
    return [
      for (final (index, field)
          in ['opportunities', 'collectors', 'localities'].indexed)
        (inputs[index].data![field] as List).cast<Map<String, dynamic>>(),
    ];
  }

  Future<void> _assign(
      String requestId, List<Map<String, dynamic>> team) async {
    final s = AppLocalizations.of(context);
    setState(() => _assigning = true);
    try {
      final collectorId = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(s.collectionAssign),
          children: [
            for (final collector in team)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, collector['user_id']),
                child: Text(collector['full_name'] as String? ?? ''),
              ),
          ],
        ),
      );
      if (collectorId == null || !mounted) return;
      await _dio.post<void>(
          '/api/pickups/${Uri.encodeComponent(requestId)}/assignment',
          data: {'collector_id': collectorId});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.adminFailure)));
      }
    } finally {
      if (mounted) {
        setState(() {
          _assigning = false;
          _data = _load();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final material = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.collectionOpportunities),
        actions: [
          IconButton(
            tooltip: s.hhRefresh,
            onPressed:
                _assigning ? null : () => setState(() => _data = _load()),
            icon: const Icon(Icons.refresh),
          )
        ],
      ),
      body: FutureBuilder(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data;
          if (data == null) return Center(child: Text(s.adminFailure));
          final opportunities = data[0];
          final team = data[1];
          final localityIds =
              opportunities.map((row) => row['locality_id']).toSet();
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (opportunities.isEmpty) Text(s.adminEmpty),
              if (opportunities.isNotEmpty) ...[
                Text(s.collectionLocalityPoints),
                const SizedBox(height: 8),
                SizedBox(
                  height: 280,
                  child: CollectionMap(
                    pickups: const [],
                    points: [
                      for (final row in data[2])
                        if (localityIds.contains(row['locality_id']) &&
                            row['latitude'] is num &&
                            row['longitude'] is num)
                          CollectionMapPoint(
                            LatLng((row['latitude'] as num).toDouble(),
                                (row['longitude'] as num).toDouble()),
                            row['locality_name'] as String,
                          ),
                    ],
                  ),
                ),
              ],
              if (team.isEmpty && opportunities.isNotEmpty)
                Text("${s.adminCollectors} · ${s.adminEmpty}"),
              for (final row in opportunities)
                ListTile(
                  title: Text(row['locality_id'] as String),
                  subtitle: Text([
                    row['request_id'],
                    if (row['booking_type'] == 'society') s.societyBooking,
                    row['preferred_date'],
                    pickupTimeSlot(
                        context, row['preferred_time_slot'] as String),
                    (row['materials'] as List).join(', '),
                  ].join(' · ')),
                  trailing: FilledButton(
                    onPressed: _assigning || team.isEmpty
                        ? null
                        : () => _assign(row['request_id'] as String, team),
                    child: Text(s.collectionAssign),
                  ),
                ),
              Row(children: [
                IconButton(
                  tooltip: material.previousPageTooltip,
                  onPressed: _assigning || _offset == 0
                      ? null
                      : () => setState(() {
                            _offset -= 25;
                            _data = _load();
                          }),
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  tooltip: material.nextPageTooltip,
                  onPressed: _assigning || opportunities.length < 25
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
    );
  }
}

Future<bool> showWeighingForm(
  BuildContext context,
  Map<String, dynamic> pickup,
  String collectorId,
) async {
  final s = AppLocalizations.of(context);
  final form = GlobalKey<FormState>();
  final materials = (pickup['materials'] as List).cast<String>();
  final references = HouseholdApiService().fetchPriceBoard().then((prices) {
    final result = <String, double>{};
    final locality = (pickup['locality_id'] as String).replaceAll('_', ' ');
    for (final price in prices) {
      if (price.qualityGrade != 'standard' ||
          price.marketStage != 'household_buying') {
        continue;
      }
      if (price.locality == locality) {
        result[price.materialId] = price.indicativeRatePerKg;
      } else if (price.locality == 'ballari general') {
        result.putIfAbsent(price.materialId, () => price.indicativeRatePerKg);
      }
    }
    return result;
  }, onError: (Object _) => <String, double>{});
  final weights = <String, double>{};
  final rates = <String, double>{};
  var busy = false;
  var error = false;
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => StatefulBuilder(
          builder: (context, setState) {
            Widget amount(
                    String label, Map<String, double> values, String material,
                    {required bool weight}) =>
                TextFormField(
                  enabled: !busy,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: label),
                  validator: (raw) {
                    final value = double.tryParse(raw?.trim() ?? '');
                    return value == null ||
                            !value.isFinite ||
                            value < 0 ||
                            (weight && value == 0)
                        ? s.priceInvalid
                        : null;
                  },
                  onSaved: (raw) =>
                      values[material] = double.parse(raw!.trim()),
                );
            return PopScope(
              canPop: !busy,
              child: AlertDialog(
                title: Text(s.collectionWeigh),
                content: SingleChildScrollView(
                  child: Form(
                    key: form,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (pickup['booking_type'] == 'society') Text(s.societyBooking),
                        if (pickup['accepted_fee_paise'] case final int quote) ...[
                          Text('${s.convenienceFee} ₹${(quote / 100).toStringAsFixed(2)}'),
                          Text(s.pickupFeeHelp),
                        ],
                        if (pickup['notes'] case final String notes)
                          Text(notes),
                        for (final material in materials) ...[
                          const SizedBox(height: 14),
                          Text(material,
                              style: Theme.of(context).textTheme.titleSmall),
                          FutureBuilder(
                            future: references,
                            builder: (context, snapshot) {
                              final reference = snapshot.data?[material];
                              if (reference == null) {
                                return const SizedBox.shrink();
                              }
                              return Text(
                                "${s.priceHouseholdBuying} · ${s.pricePerKg(reference.toStringAsFixed(2))}",
                                style: Theme.of(context).textTheme.bodySmall,
                              );
                            },
                          ),
                          amount(s.collectionWeight, weights, material,
                              weight: true),
                          amount(s.collectionRate, rates, material,
                              weight: false),
                        ],
                        if (error) Text(s.adminFailure),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed:
                        busy ? null : () => Navigator.pop(context, false),
                    child: Text(
                        MaterialLocalizations.of(context).cancelButtonLabel),
                  ),
                  FilledButton(
                    onPressed: busy || materials.isEmpty
                        ? null
                        : () async {
                            if (!form.currentState!.validate()) return;
                            form.currentState!.save();
                            setState(() {
                              busy = true;
                              error = false;
                            });
                            try {
                              await ApiClient.instance.dio
                                  .post<void>('/api/transactions', data: {
                                'request_id': pickup['request_id'],
                                'household_id': pickup['household_id'],
                                'locality_id': pickup['locality_id'],
                                'collector_id': collectorId,
                                'recorded_by_user_id': collectorId,
                                'entry_mode': 'collector_self',
                                'weighed_at':
                                    DateTime.now().toUtc().toIso8601String(),
                                'materials': [
                                  for (final material in materials)
                                    {
                                      'material_type': material,
                                      'actual_weight_kg': weights[material],
                                      'agreed_rate_per_kg': rates[material],
                                    },
                                ],
                              });
                              if (context.mounted) Navigator.pop(context, true);
                            } catch (_) {
                              if (context.mounted) {
                                setState(() {
                                  busy = false;
                                  error = true;
                                });
                              }
                            }
                          },
                    child: busy
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(
                            MaterialLocalizations.of(context).saveButtonLabel),
                  ),
                ],
              ),
            );
          },
        ),
      ) ??
      false;
}
