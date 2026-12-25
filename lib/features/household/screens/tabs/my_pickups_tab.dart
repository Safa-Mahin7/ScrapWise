import 'package:intl/intl.dart';
import '../../household_strings.dart';
import 'package:flutter/material.dart';
import '../../models/pickup_booking_model.dart';
import '../../services/household_api_service.dart';

String pickupStatus(BuildContext context, PickupBookingResponse pickup) {
  if (pickup.status == 'pending' && pickup.assignedCollectorId != null) {
    return householdStrings(context).hhAssigned;
  }
  return recordStatus(context, pickup.status);
}

String recordStatus(BuildContext context, Object? status) {
  final strings = householdStrings(context);
  return switch (status) {
    'pending' => strings.hhPending,
    'awaiting_fee_payment' => 'Awaiting booking fee verification',
    'assigned' => strings.hhAssigned,
    'accepted' => strings.hhAccepted,
    'awaiting_household_confirmation' => strings.hhAwaiting,
    'confirmed' || 'completed' => strings.hhCompleted,
    'cancelled' => strings.hhCancelled,
    'disputed' => strings.hhDisputed,
    String value => value,
    _ => '',
  };
}

Object? _payout(Map<String, dynamic> record) =>
    record['household_payout'] ?? record['total_amount'];

String _inr(Object? value) =>
    value is num ? '₹${value.toStringAsFixed(2)}' : '—';

class MyPickupsTab extends StatelessWidget {
  const MyPickupsTab({
    super.key,
    required this.pickups,
    required this.transactions,
    required this.onRequestPickup,
    required this.onOpen,
    required this.onRefresh,
    required this.apiService,
    this.preview = false,
  });

  final Future<List<PickupBookingResponse>> pickups;
  final Future<List<Map<String, dynamic>>> transactions;
  final VoidCallback onRequestPickup;
  final ValueChanged<PickupBookingResponse> onOpen;
  final VoidCallback onRefresh;
  final bool preview;
  final HouseholdApiService apiService;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
              preview
                  ? householdStrings(context).hhRecent
                  : householdStrings(context).hhPickups,
              style: Theme.of(context).textTheme.headlineSmall),
          trailing: IconButton(
            tooltip: householdStrings(context).hhRefresh,
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh),
          ),
        ),
        FutureBuilder(
          future: pickups,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            final records = snapshot.data;
            if (records == null) {
              return ListTile(
                  title: Text(householdStrings(context).hhPickupError));
            }
            if (records.isEmpty) {
              return ListTile(
                title: Text(householdStrings(context).hhNoPickups),
                subtitle: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: onRequestPickup,
                    child: Text(householdStrings(context).hhSchedule),
                  ),
                ),
              );
            }
            return Column(
              children: [
                for (final pickup in preview ? records.take(4) : records)
                  ListTile(
                    leading: const Icon(Icons.inventory_2_outlined),
                    title: Text(pickup.materials
                        .map((value) => value.replaceAll('_', ' '))
                        .join(', ')),
                    subtitle: Text([
                      MaterialLocalizations.of(context).formatMediumDate(pickup.preferredDate),
                      if (pickup.bookingType == 'society') householdStrings(context).societyBooking,
                    ].join(' · ')),
                    trailing: Text(pickupStatus(context, pickup)),
                    onTap: () => onOpen(pickup),
                  ),
              ],
            );
          },
        ),
        FutureBuilder(
          future: transactions,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            final records = snapshot.data;
            if (records == null) {
              return ListTile(
                  title: Text(householdStrings(context).hhTransactionError));
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (records.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 4),
                    child: Text(householdStrings(context).hhTransactions,
                        style: Theme.of(context).textTheme.titleMedium),
                  ),
                if (!preview && records.isNotEmpty)
                  _ConfirmedTotals(records: records),
                for (final record in preview ? records.take(4) : records)
                  ListTile(
                    leading: const Icon(Icons.receipt_long_outlined),
                    title: Text(
                        recordStatus(context, record['transaction_status'])),
                    trailing: Text(_inr(_payout(record))),
                    onTap: () => showTransaction(context, record),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> showTransaction(
      BuildContext context, Map<String, dynamic> record) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _TransactionDialog(record: record, apiService: apiService),
    );
    if (changed == true && context.mounted) onRefresh();
  }
}

class _ConfirmedTotals extends StatelessWidget {
  const _ConfirmedTotals({required this.records});
  final List<Map<String, dynamic>> records;

  @override
  Widget build(BuildContext context) {
    final strings = householdStrings(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final number = NumberFormat.decimalPattern(locale)
      ..maximumFractionDigits = 2;
    final money =
        NumberFormat.currency(locale: locale, symbol: '₹', decimalDigits: 2);
    final confirmed =
        records.where((record) => record['transaction_status'] == 'confirmed');
    if (confirmed.isEmpty) return const SizedBox.shrink();
    final value = _sum(confirmed.map(_payout));
    final weight = _sum(confirmed.expand<Object?>((record) {
      final materials = record['materials'];
      if (materials is! List || materials.isEmpty) return [null];
      return materials
          .map((line) => line is Map ? line['actual_weight_kg'] : null);
    }));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
        spacing: 20,
        runSpacing: 6,
        children: [
          Text(
              '${strings.hhHomeCollections}: ${number.format(confirmed.length)}'),
          if (weight != null)
            Text('${strings.hhHomeWeight}: ${number.format(weight)} kg'),
          if (value != null)
            Text('${strings.hhHomeValue}: ${money.format(value)}'),
        ],
      ),
    );
  }

  static num? _sum(Iterable<Object?> amounts) {
    num total = 0;
    for (final amount in amounts) {
      if (amount is! num || !amount.isFinite || amount < 0) return null;
      total += amount;
    }
    return total;
  }
}

class _TransactionDialog extends StatefulWidget {
  const _TransactionDialog({required this.record, required this.apiService});
  final HouseholdApiService apiService;
  final Map<String, dynamic> record;

  @override
  State<_TransactionDialog> createState() => _TransactionDialogState();
}

class _TransactionDialogState extends State<_TransactionDialog> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _decide(bool confirm) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await widget.apiService.decideTransaction(
        transactionId: widget.record['transaction_id'] as String,
        householdId: widget.record['household_id'] as String,
        confirm: confirm,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(recordStatus(context, record['transaction_status'])),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in (record['materials'] as List<dynamic>? ?? []))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    '${line['material_type']}\n'
                    '${line['actual_weight_kg']} kg × ₹${line['agreed_rate_per_kg']}/kg = '
                    '₹${((line['actual_weight_kg'] as num) * (line['agreed_rate_per_kg'] as num)).toStringAsFixed(2)}',
                  ),
                ),
              Text(
                  '${householdStrings(context).grossScrapValue} ${_inr(record['total_amount'])}',
                  style: Theme.of(context).textTheme.titleMedium),
              if (record['household_payout'] is num) ...[
                const SizedBox(height: 8),
                Text('${record['booking_type'] == 'society' ? householdStrings(context).societyBooking : householdStrings(context).hhHousehold}'
                    ' · ${householdStrings(context).convenienceFee} ${_inr(record['convenience_fee'])}'),
                Text('${householdStrings(context).netPayout} ${_inr(_payout(record))}',
                    style: Theme.of(context).textTheme.titleMedium),
                if (record['transaction_status'] == 'awaiting_household_confirmation' &&
                    (record['convenience_fee'] as num? ?? 0) > 0)
                  Text(householdStrings(context).pickupFeeHelp),
              ],
              if (_busy) const LinearProgressIndicator(),
              if (_failed) Text(householdStrings(context).hhDecisionError),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).closeButtonLabel)),
          if (record['transaction_status'] ==
              'awaiting_household_confirmation') ...[
            OutlinedButton(
                onPressed: _busy ? null : () => _decide(false),
                child: Text(householdStrings(context).hhDispute)),
            FilledButton(
                onPressed: _busy ? null : () => _decide(true),
                child: Text(householdStrings(context).hhConfirm)),
          ],
        ],
      ),
    );
  }
}
