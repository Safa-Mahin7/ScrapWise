import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:url_launcher/url_launcher.dart';

import '../../core/network/api_client.dart';
import '../../l10n/app_localizations.dart';
import '../auth/services/session_controller.dart';
import '../household/models/scrap_material.dart';
import '../onboarding/providers/locale_provider.dart';
import 'weighing_screen.dart';

typedef CollectorRow = Map<String, dynamic>;

class CollectorDashboard extends ConsumerStatefulWidget {
  const CollectorDashboard({super.key, required this.session, this.dio});

  final SessionController session;
  final Dio? dio;

  @override
  ConsumerState<CollectorDashboard> createState() => _CollectorDashboardState();
}

class _CollectorDashboardState extends ConsumerState<CollectorDashboard> {
  late final _dio = widget.dio ?? ApiClient.instance.dio;
  late var _data = _load();
  int _tab = 0;
  int _offset = 0;
  bool _signingOut = false;

  Future<List<CollectorRow>> _load() => Future.wait([
        _dio
            .get<CollectorRow>('/api/platform/collector/pickups')
            .then((r) => r.data!),
        _dio.get<CollectorRow>('/api/platform/collector/history',
            queryParameters: {'offset': _offset}).then((r) => r.data!),
      ]);

  void _refresh([int? offset]) => setState(() {
        _offset = offset ?? _offset;
        _data = _load();
      });

  Future<void> _open(Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Surface unavailable platform handlers below.
    }
    if (mounted) _notice(AppLocalizations.of(context).adminFailure);
  }

  void _notice(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _account(String? trader) => showDialog<void>(
        context: context,
        builder: (context) {
          final s = AppLocalizations.of(context);
          final user = widget.session.user;
          return AlertDialog(
            title: Text(s.hhProfile),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user?['full_name']?.toString() ?? ''),
                  Text(user?['mobile']?.toString() ?? '',
                      textDirection: TextDirection.ltr),
                  if (trader != null) Text('${s.adminTraders} · $trader'),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: Localizations.localeOf(context).languageCode,
                    decoration: InputDecoration(labelText: s.hhLanguage),
                    items: [
                      for (final entry in const {
                        'en': 'English',
                        'kn': 'ಕನ್ನಡ',
                        'hi': 'हिन्दी',
                        'te': 'తెలుగు',
                        'ur': 'اردو',
                      }.entries)
                        DropdownMenuItem(
                            value: entry.key, child: Text(entry.value)),
                    ],
                    onChanged: (code) {
                      if (code != null) {
                        ref
                            .read(localeProvider.notifier)
                            .setLocale(Locale(code));
                      }
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: _signingOut
                    ? null
                    : () async {
                        _signingOut = true;
                        Navigator.pop(context);
                        try {
                          await widget.session.signOut();
                        } catch (_) {
                          // The session controller has cleared local credentials.
                        } finally {
                          _signingOut = false;
                        }
                      },
                child: Text(s.adminSignOut),
              ),
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child:
                      Text(MaterialLocalizations.of(context).closeButtonLabel)),
            ],
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return FutureBuilder(
      future: _data,
      builder: (context, snapshot) {
        final data = snapshot.data;
        final pickups =
            (data?[0]['pickups'] as List?)?.cast<CollectorRow>() ?? [];
        final history =
            (data?[1]['records'] as List?)?.cast<CollectorRow>() ?? [];
        return Scaffold(
          backgroundColor: const Color(0xfffaf8ef),
          appBar: AppBar(
            backgroundColor: const Color(0xff163e32),
            foregroundColor: Colors.white,
            title: const Text('ScrapWise', style: TextStyle(color: Colors.white)),
            actions: [
              PopupMenuButton<String>(
                tooltip: s.hhLanguage,
                icon: const Icon(Icons.translate),
                initialValue: Localizations.localeOf(context).languageCode,
                onSelected: (code) => ref.read(localeProvider.notifier).setLocale(Locale(code)),
                itemBuilder: (_) => [
                  for (final entry in const {'en': 'English', 'kn': 'ಕನ್ನಡ', 'hi': 'हिन्दी', 'te': 'తెలుగు', 'ur': 'اردو'}.entries)
                    PopupMenuItem(value: entry.key, child: Text(entry.value)),
                ],
              ),
              IconButton(
                  tooltip: s.hhProfile,
                  icon: const Icon(Icons.account_circle_outlined),
                  onPressed: () =>
                      _account(data?[1]['trader_name'] as String?)),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (index) {
              setState(() => _tab = index);
              _refresh(0);
            },
            destinations: [
              NavigationDestination(
                  icon: const Icon(Icons.home_outlined), label: s.hhHome),
              NavigationDestination(
                  icon: const Icon(Icons.local_shipping_outlined),
                  label: s.hhPickups),
              NavigationDestination(
                  icon: const Icon(Icons.history), label: s.collectorHistory),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: RefreshIndicator(
                  onRefresh: () async {
                    _refresh();
                    await _data.then<void>((_) {}, onError: (Object _) {});
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    children: [
                      if (snapshot.connectionState != ConnectionState.done)
                        const LinearProgressIndicator()
                      else if (snapshot.hasError)
                        ListTile(
                            title: Text(s.adminFailure),
                            trailing: IconButton(
                                tooltip: s.hhRefresh,
                                onPressed: _refresh,
                                icon: const Icon(Icons.refresh)))
                      else if (_tab == 0)
                        ..._home(
                            s, pickups.length, data?[1]['confirmed_count'] ?? 0)
                      else if (_tab == 1) ...[
                        _heading(s.hhPickups),
                        if (pickups.isEmpty) Text(s.collectorEmpty),
                        for (final pickup in pickups) _pickup(pickup, s),
                      ] else ...[
                        _heading(s.collectorHistory),
                        if (history.isEmpty) Text(s.adminEmpty),
                        for (final row in history) _record(row, s),
                        if (_offset > 0 || data?[1]['has_more'] == true)
                          Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                IconButton(
                                    tooltip: MaterialLocalizations.of(context)
                                        .previousPageTooltip,
                                    onPressed: _offset > 0
                                        ? () => _refresh(_offset - 30)
                                        : null,
                                    icon: const Icon(Icons.chevron_left)),
                                IconButton(
                                    tooltip: MaterialLocalizations.of(context)
                                        .nextPageTooltip,
                                    onPressed: data?[1]['has_more'] == true
                                        ? () => _refresh(_offset + 30)
                                        : null,
                                    icon: const Icon(Icons.chevron_right)),
                              ]),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _heading(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Text(title, style: Theme.of(context).textTheme.headlineSmall),
      );

  List<Widget> _home(AppLocalizations s, int pending, int confirmed) => [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
              color: const Color(0xff163e32),
              borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            Expanded(
                child: Text(
              s.hhGreeting(widget.session.user?['full_name']?.toString() ?? ''),
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(color: Colors.white),
            )),
            const _CollectionIllustration(),
          ]),
        ),
        const SizedBox(height: 20),
        Wrap(spacing: 32, runSpacing: 12, children: [
          _count(s.hhHomePending, pending),
          _count(s.hhHomeCollections, confirmed),
        ]),
        const SizedBox(height: 20),
        FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: () {
              setState(() => _tab = 1);
              _refresh(0);
            },
            icon: const Icon(Icons.local_shipping_outlined),
            label: Text(s.hhPickups)),
        TextButton.icon(
            style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: () {
              setState(() => _tab = 2);
              _refresh(0);
            },
            icon: const Icon(Icons.history),
            label: Text(s.collectorHistory)),
      ];

  Widget _count(String label, int count) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$count', style: Theme.of(context).textTheme.headlineMedium),
          Text(label)
        ],
      );

  Widget _pickup(CollectorRow row, AppLocalizations s) {
    final mobile = row['household_mobile'] as String?;
    final lat = row['latitude'];
    final lon = row['longitude'];
    final directions = lat is num &&
        lon is num &&
        lat.isFinite &&
        lon.isFinite &&
        lat.abs() <= 90 &&
        lon.abs() <= 180;
    final slot = switch (row['preferred_time_slot']) {
      'morning' => s.hhMorning,
      'afternoon' => s.hhAfternoon,
      'evening' => s.hhEvening,
      final String value => value,
      _ => '',
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(localityLabel(row['locality_id']),
              style: Theme.of(context).textTheme.titleLarge),
          Text('${_date(row['preferred_date'])} · $slot · ${s.hhAssigned}'),
          if (row['booking_type'] == 'society') Text(s.societyBooking),
          if (row['notes'] case final String notes) Text(notes),
          if (mobile != null) Text(mobile, textDirection: TextDirection.ltr),
          const SizedBox(height: 8),
          Wrap(spacing: 12, runSpacing: 8, children: [
            for (final id in (row['materials'] as List).cast<String>())
              _MaterialLabel(id),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
                onPressed: mobile == null
                    ? null
                    : () => _open(Uri(scheme: 'tel', path: mobile)),
                icon: const Icon(Icons.call_outlined),
                label: Text(s.collectorCall)),
            OutlinedButton.icon(
                onPressed: directions
                    ? () => _open(Uri.https('www.google.com', '/maps/dir/',
                        {'api': '1', 'destination': '$lat,$lon'}))
                    : null,
                icon: const Icon(Icons.directions_outlined),
                label: Text(s.collectorDirections)),
            FilledButton.icon(
                onPressed: () async {
                  final submitted =
                      await Navigator.of(context).push<bool>(MaterialPageRoute(
                    builder: (_) => WeighingScreen(
                        pickup: row,
                        dio: _dio,
                        collectorId: widget.session.user!['user_id'] as String),
                  ));
                  if (submitted == true && mounted) {
                    _refresh();
                    _notice(AppLocalizations.of(context).collectorSubmitted);
                  }
                },
                icon: const Icon(Icons.scale_outlined),
                label: Text(s.collectorCollect)),
          ]),
        ]),
      ),
    );
  }

  Widget _record(CollectorRow row, AppLocalizations s) {
    final materials = (row['materials'] as List).cast<CollectorRow>();
    final weight = materials.fold<double>(
        0,
        (sum, item) =>
            sum + ((item['actual_weight_kg'] as num?)?.toDouble() ?? 0));
    final status = switch (row['transaction_status']) {
      'awaiting_household_confirmation' => s.hhAwaiting,
      'confirmed' => s.collectorConfirmed,
      'disputed' => s.hhDisputed,
      'cancelled' => s.hhCancelled,
      _ => s.hhHomeUnavailable,
    };
    return ListTile(
      onTap: () {
        final id = Uri.encodeComponent(row['transaction_id'] as String);
        final receipt = _dio
            .get<CollectorRow>('/api/platform/collector/history/$id/receipt');
        showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(localityLabel(row['locality_id'])),
            scrollable: true,
            content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_date(row['weighed_at'])),
                  Text(status),
                  if (row['household_payout'] case final num net) ...[
                    Text('${s.convenienceFee} ₹${(row['convenience_fee'] as num).toStringAsFixed(2)}'),
                    Text('${s.netPayout} ₹${net.toStringAsFixed(2)}'),
                  ],
                  for (final line in materials)
                    Text(
                        "${bookingMaterialLabel(line['material_type'] as String)} ? ${s.collectionWeightValue(line['actual_weight_kg'].toString())}"),
                  FutureBuilder(
                    future: receipt,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) return Text(s.adminFailure);
                      if (snapshot.data?.data?['receipt_recorded'] == true) {
                        return Text(s.collectorReceiptRecorded);
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ]),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child:
                      Text(MaterialLocalizations.of(context).closeButtonLabel))
            ],
          ),
        );
      },
      contentPadding: const EdgeInsets.symmetric(vertical: 8),
      leading: const Icon(Icons.receipt_long_outlined),
      title: Text(
          '${localityLabel(row['locality_id'])} · ${_date(row['weighed_at'])}'),
      subtitle: Text([
        status,
        materials
            .map(
                (line) => bookingMaterialLabel(line['material_type'] as String))
            .join(', '),
        '${s.collectionWeightValue(weight.toStringAsFixed(2))} · ₹${(row['total_amount'] as num).toStringAsFixed(2)}',
        if (row['household_payout'] case final num net)
          '${s.netPayout} ₹${net.toStringAsFixed(2)}',
      ].join('\n')),
    );
  }

  String _date(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null
        ? ''
        : DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag())
            .format(date.toLocal());
  }
}

String localityLabel(Object? id) => (id?.toString() ?? '')
    .split('_')
    .where((word) => word.isNotEmpty)
    .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
    .join(' ');

class _MaterialLabel extends StatelessWidget {
  const _MaterialLabel(this.id);
  final String id;
  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(collectorMaterialIcon(id), size: 22),
        const SizedBox(width: 6),
        Flexible(child: Text(bookingMaterialLabel(id))),
      ]);
}

class _CollectionIllustration extends StatelessWidget {
  const _CollectionIllustration();
  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 92,
        height: 76,
        child: Stack(children: [
          PositionedDirectional(
              end: 6,
              top: 0,
              child: Icon(Icons.recycling, size: 40, color: Color(0xffc7dc7d))),
          PositionedDirectional(
              start: 0,
              bottom: 0,
              child: Icon(Icons.local_shipping_outlined,
                  size: 58, color: Color(0xffe4edc7))),
        ]),
      );
}
