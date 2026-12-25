import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../l10n/app_localizations.dart';
import '../household/models/scrap_material.dart';
import '../household/services/household_api_service.dart';

class WeighingScreen extends StatefulWidget {
  const WeighingScreen(
      {super.key, required this.pickup, required this.collectorId, this.dio});

  final Map<String, dynamic> pickup;
  final String collectorId;
  final Dio? dio;

  @override
  State<WeighingScreen> createState() => _WeighingScreenState();
}

class _WeighingScreenState extends State<WeighingScreen> {
  late final _dio = widget.dio ?? ApiClient.instance.dio;
  final _form = GlobalKey<FormState>();
  late final _materials =
      (widget.pickup['materials'] as List).cast<String>().toSet();
  late final _weights = {
    for (final id in _materials) id: TextEditingController()
  };
  late final _rates = {
    for (final id in _materials) id: TextEditingController()
  };
  late final _references = _loadReferences();
  bool _busy = false;
  bool _submitting = false;
  bool _conflict = false;
  bool _error = false;

  Future<Map<String, double>> _loadReferences() async {
    final prices = await HouseholdApiService(dio: _dio).fetchPriceBoard();
    final locality =
        (widget.pickup['locality_id'] as String).replaceAll('_', ' ');
    final rates = <String, double>{};
    for (final price in prices) {
      if (price.qualityGrade != 'standard' ||
          price.marketStage != 'household_buying') {
        continue;
      }
      if (price.locality == locality) {
        rates[price.materialId.toLowerCase()] = price.indicativeRatePerKg;
      } else if (price.locality == 'ballari general') {
        rates.putIfAbsent(
            price.materialId.toLowerCase(), () => price.indicativeRatePerKg);
      }
    }
    return rates;
  }

  @override
  void dispose() {
    for (final controller in [..._weights.values, ..._rates.values]) {
      controller.dispose();
    }
    super.dispose();
  }

  double? _number(String raw) {
    final normalized = raw.trim().replaceAll('٫', '.').split('').map((char) {
      final point = char.codeUnitAt(0);
      for (final zero in [0x0660, 0x06f0, 0x0966, 0x0ce6, 0x0c66]) {
        if (point >= zero && point < zero + 10) return '${point - zero}';
      }
      return char;
    }).join();
    if (!RegExp(r'^(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)$').hasMatch(normalized)) {
      return null;
    }
    final number = double.tryParse(normalized);
    return number != null && number.isFinite ? number : null;
  }

  double _weight(String id) => _number(_weights[id]!.text) ?? 0;
  double _amount(String id) => _weight(id) * (_number(_rates[id]!.text) ?? 0);
  double get _totalWeight =>
      _materials.fold(0.0, (sum, id) => sum + _weight(id));
  double get _totalAmount =>
      _materials.fold(0.0, (sum, id) => sum + _amount(id));

  Future<void> _complete() async {
    if (_busy || _conflict || !_form.currentState!.validate()) return;
    final s = AppLocalizations.of(context);
    if (!_totalWeight.isFinite || !_totalAmount.isFinite) {
      setState(() => _error = true);
      return;
    }
    setState(() {
      _busy = true;
      _error = false;
    });
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.collectorComplete),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_totals(s)),
              if (widget.pickup['fee_collection_mode'] == 'manual' || widget.pickup['fee_collection_mode'] == 'demo') ...[
                const Text('Pay the household the full scrap value. Booking fee is separate.'),
              ] else if (widget.pickup['accepted_fee_paise'] case final int quote) ...[
                const SizedBox(height: 8),
                Text('${s.convenienceFee} ${_money(_totalAmount > quote / 100 ? quote / 100 : 0)}'),
                Text(s.pickupFeeHelp),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(s.collectorComplete)),
        ],
      ),
    );
    if (!mounted) return;
    if (approved != true) {
      setState(() => _busy = false);
      return;
    }
    setState(() => _submitting = true);
    try {
      await _dio.post<void>('/api/transactions', data: {
        'request_id': widget.pickup['request_id'],
        'household_id': widget.pickup['household_id'],
        'locality_id': widget.pickup['locality_id'],
        'collector_id': widget.collectorId,
        'recorded_by_user_id': widget.collectorId,
        'entry_mode': 'collector_self',
        'weighed_at': DateTime.now().toUtc().toIso8601String(),
        'materials': [
          for (final id in _materials)
            {
              'material_type': id,
              'actual_weight_kg': _weight(id),
              'agreed_rate_per_kg': _number(_rates[id]!.text),
            },
        ],
      });
      if (!mounted) return;
      setState(() => _busy = false);
      Navigator.pop(context, true);
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _submitting = false;
        _error = true;
        _conflict = error.response?.statusCode == 409;
      });
    }
  }

  String _money(double amount) => '₹${amount.toStringAsFixed(2)}';
  String _totals(AppLocalizations s) =>
      '${s.collectionWeightValue(_totalWeight.toStringAsFixed(2))} · ${_money(_totalAmount)}';

  Widget _field(String label, TextEditingController controller,
          {bool positive = false}) =>
      TextFormField(
        controller: controller,
        enabled: !_busy,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        style: Theme.of(context).textTheme.titleLarge,
        decoration: InputDecoration(
            labelText: label, border: const OutlineInputBorder()),
        onChanged: (_) => setState(() {}),
        validator: (raw) {
          final number = _number(raw ?? '');
          return number == null || (positive && number <= 0)
              ? AppLocalizations.of(context).priceInvalid
              : null;
        },
      );

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: Text(s.collectorCollect)),
        backgroundColor: const Color(0xfffaf8ef),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Form(
              key: _form,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final id in _materials) ...[
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(collectorMaterialIcon(id), size: 34),
                          title: Text(bookingMaterialLabel(id),
                              style: Theme.of(context).textTheme.titleLarge),
                          subtitle: FutureBuilder(
                            future: _references,
                            builder: (context, snapshot) {
                              final rate = snapshot.data?[id.toLowerCase()];
                              if (snapshot.connectionState !=
                                  ConnectionState.done) {
                                return const LinearProgressIndicator();
                              }
                              return Text(snapshot.hasError
                                  ? s.adminFailure
                                  : rate == null
                                      ? s.priceUnavailable
                                      : '${s.priceHouseholdBuying} · ${s.pricePerKg(rate.toStringAsFixed(2))}');
                            },
                          ),
                        ),
                        const SizedBox(height: 10),
                        _field(s.collectionWeight, _weights[id]!,
                            positive: true),
                        const SizedBox(height: 12),
                        _field(s.collectionRate, _rates[id]!),
                        const SizedBox(height: 8),
                        Text(_money(_amount(id)), textAlign: TextAlign.end),
                        const Divider(height: 32),
                      ],
                      if (_error)
                        Text(_conflict ? s.collectorConflict : s.adminFailure,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error)),
                    ]),
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.all(12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(_totals(s),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 54)),
                      onPressed: _busy || _conflict || _materials.isEmpty
                          ? null
                          : _complete,
                      child: _submitting
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(s.collectorComplete),
                    ),
                  ]),
            ),
          ),
        ),
      ),
    );
  }
}

IconData collectorMaterialIcon(String id) =>
    ScrapMaterial.standardMaterials
        .where((material) => material.id.toLowerCase() == id.toLowerCase())
        .firstOrNull
        ?.icon ??
    Icons.inventory_2_outlined;
