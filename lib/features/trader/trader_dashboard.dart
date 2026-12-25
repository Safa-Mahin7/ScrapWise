import 'dart:async';
import 'inventory_workspace.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:latlong2/latlong.dart';

import '../../core/network/api_client.dart';
import '../../l10n/app_localizations.dart';
import '../admin/managed_invitation_dialog.dart';
import '../auth/services/session_controller.dart';
import '../household/household_strings.dart';
import '../household/models/scrap_material.dart';
import '../household/screens/tabs/household_illustration.dart';
import '../household/screens/tabs/my_pickups_tab.dart' show recordStatus;
import '../maps/collection_map.dart';
import '../onboarding/providers/locale_provider.dart';
import '../prices/market_price_management.dart';

typedef _Row = Map<String, dynamic>;

List<_Row> _rows(Object? value) =>
    value is List ? value.whereType<_Row>().toList() : const [];

enum _Page {
  home,
  opportunities,
  collections,
  team,
  inventory,
  fees,
  map,
  forecast,
  market,
  analytics,
  profile,
  security
}

class TraderDashboard extends ConsumerStatefulWidget {
  const TraderDashboard({super.key, required this.session, this.dio});
  final SessionController session;
  final Dio? dio;

  @override
  ConsumerState<TraderDashboard> createState() => _TraderDashboardState();
}

class _TraderDashboardState extends ConsumerState<TraderDashboard> {
  static const _forest = Color(0xff153b2d);
  static const _paper = Color(0xfff5f6ef);
  late final _dio = widget.dio ?? ApiClient.instance.dio;
  late Future<List<_Row>> _data = _load();
  _Page _page = _Page.home;
  bool _collapsed = false;
  bool _busy = false;
  int _offset = 0;
  int _revision = 0;
  int _layer = 0;
  String? _locality, _material, _slot, _date;
  String _teamSearch = '';
  bool _forecastAscending = false;

  Timer? _refreshTimer;
  int _pendingReads = 0;
  int _loadGeneration = 0;
  _Row? _cachedProfile, _cachedLocalities;
  DateTime? _metadataLoadedAt;

  @override
  void initState() {
    super.initState();
    _refreshTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      if (mounted &&
          !_busy &&
          _pendingReads == 0 &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
          (_page == _Page.home ||
              _page == _Page.opportunities ||
              _page == _Page.map)) {
        _reload(background: true);
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  AppLocalizations get _s => AppLocalizations.of(context);

  Future<_Row> _get(String path, [Map<String, Object?>? query]) async =>
      (await _dio.get<_Row>(path, queryParameters: query)).data!;

  Future<List<_Row>> _load({bool background = false}) async {
    final generation = ++_loadGeneration;
    _pendingReads++;
    // Reuse recently loaded metadata only for automatic polling.
    // Manual navigation, refresh and writes still request fresh data.
    final loadedAt = _metadataLoadedAt;
    final reuse = background &&
        _cachedProfile != null &&
        _cachedLocalities != null &&
        loadedAt != null &&
        DateTime.now().difference(loadedAt) < const Duration(minutes: 2);
    try {
      final result = await Future.wait<_Row>([
        _get('/api/platform/trader/workspace', {
          'offset': _offset,
          if (_locality != null) 'locality_id': _locality,
          if (_material != null) 'material_id': _material,
          if (_slot != null) 'time_slot': _slot,
          if (_date != null) 'preferred_date': _date,
        }),
        if (reuse) Future.value(_cachedProfile!)
        else _get('/api/platform/trader/profile'),
        if (reuse) Future.value(_cachedLocalities!)
        else _get('/api/platform/localities'),
      ]);
      if (!reuse && generation == _loadGeneration) {
        _cachedProfile = result[1];
        _cachedLocalities = result[2];
        _metadataLoadedAt = DateTime.now();
      }
      return result;
    } finally {
      _pendingReads--;
    }
  }

  bool _usesWorkspace(_Page page) => switch (page) {
        _Page.home ||
        _Page.opportunities ||
        _Page.collections ||
        _Page.team ||
        _Page.map ||
        _Page.profile =>
          true,
        _ => false,
      };

  void _reload({bool background = false}) => setState(() {
        _revision++;
        if (_usesWorkspace(_page)) _data = _load(background: background);
      });

  void _open(_Page next) {
    if (_page == next) return;
    setState(() {
      _offset = 0;
      if (next == _Page.home) {
        _locality = _material = _slot = _date = null;
      }
      _page = next;
      _revision++;
      if (_usesWorkspace(next)) _data = _load();
    });
  }

  String _label(_Page page) => switch (page) {
        _Page.home => _s.hhHome,
        _Page.opportunities => _s.collectionOpportunities,
        _Page.collections => _s.traderDeskManagement,
        _Page.team => _s.traderDeskTeam,
        _Page.inventory => _s.inventoryTitle,
        _Page.fees => _s.feeSettlements,
        _Page.map => _s.collectionIntelligence,
        _Page.forecast => _s.intelForecast,
        _Page.market => _s.traderDeskMarket,
        _Page.analytics => _s.traderDeskAnalytics,
        _Page.profile => _s.traderDeskProfile,
        _Page.security => _s.adminAccount,
      };

  static const _icons = [
    Icons.space_dashboard_outlined,
    Icons.playlist_add_check,
    Icons.local_shipping_outlined,
    Icons.groups_outlined,
    Icons.inventory_2_outlined,
    Icons.receipt_long_outlined,
    Icons.map_outlined,
    Icons.stacked_line_chart,
    Icons.price_change_outlined,
    Icons.bar_chart_outlined,
    Icons.storefront_outlined,
    Icons.security_outlined,
  ];

  Widget _navigation({bool drawer = false}) => Material(
        color: _forest,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(8),
            children: [
              if (!_collapsed || drawer)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(_s.traderDeskWorkspace,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              for (final page in _Page.values)
                Padding(
                  padding: EdgeInsets.only(
                      top: [5, 9].contains(page.index) ? 14 : 0),
                  child: Tooltip(
                    message: _label(page),
                    child: ListTile(
                      minLeadingWidth: 22,
                      contentPadding: EdgeInsets.symmetric(
                          horizontal: _collapsed && !drawer ? 8 : 12),
                      selected: page == _page,
                      selectedTileColor: const Color(0xff287a52),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      iconColor: Colors.white,
                      selectedColor: Colors.white,
                      textColor: Colors.white,
                      leading: Icon(_icons[page.index], size: 20),
                      title: _collapsed && !drawer ? null : Text(_label(page)),
                      onTap: () {
                        if (drawer) Navigator.of(context).pop();
                        _open(page);
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 960;
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
          ),
          colorScheme: theme.colorScheme.copyWith(
            primary: const Color(0xff287a52),
            surface: Colors.white,
          )),
      child: Scaffold(
        backgroundColor: _paper,
        drawer: desktop ? null : Drawer(child: _navigation(drawer: true)),
        appBar: AppBar(
          backgroundColor: _forest,
          foregroundColor: Colors.white,
          leading: desktop
              ? IconButton(
                  tooltip: _s.commandSidebar,
                  onPressed: () => setState(() => _collapsed = !_collapsed),
                  icon: const Icon(Icons.menu),
                )
              : null,
          title: const Text('ScrapWise', style: TextStyle(color: Colors.white)),
          actions: [
            PopupMenuButton<String>(
              tooltip: _s.hhLanguage,
              icon: const Icon(Icons.translate),
              onSelected: (code) =>
                  ref.read(localeProvider.notifier).setLocale(Locale(code)),
              itemBuilder: (_) => [
                for (final (code, label) in const [
                  ('en', 'English'),
                  ('kn', 'Kannada'),
                  ('hi', 'Hindi'),
                  ('te', 'Telugu'),
                  ('ur', 'Urdu')
                ])
                  PopupMenuItem(value: code, child: Text(label)),
              ],
            ),
            IconButton(
                tooltip: _s.adminAccount,
                onPressed: () => _open(_Page.security),
                icon: const Icon(Icons.account_circle_outlined)),
          ],
        ),
        body: Row(
          children: [
            if (desktop)
              SizedBox(width: _collapsed ? 64 : 230, child: _navigation()),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListTile(
                    minTileHeight: 50,
                    title: Text(_label(_page),
                        style: theme.textTheme.headlineSmall),
                    trailing: IconButton(
                        tooltip: _s.hhRefresh,
                        onPressed: _busy ? null : _reload,
                        icon: const Icon(Icons.refresh)),
                  ),
                  Expanded(child: _content()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricCard(String label, String value) => Card(
        child: SizedBox(
          width: 180,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Colors.black54)),
                const SizedBox(height: 6),
                Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      );

  Widget _content() {
    if (_page == _Page.fees) {
      return _IndependentRead(
        key: ValueKey(_revision),
        load: () => _get('/api/revenue-rewards/trader/fees'),
        builder: (data) {
          final assessments = _rows(data['assessments']);
          final payments = _rows(data['payments']);
          final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(_s.feeSettlementHelp),
              const SizedBox(height: 16),
              Wrap(spacing: 12, runSpacing: 12, children: [
                _metricCard(_s.completedPickups, '${data['completed_pickups'] ?? 0}'),
                _metricCard(_s.traderCharge, currency.format(data['fee_per_pickup'] ?? 0)),
                _metricCard(_s.withheldFees, currency.format(data['household_fees_withheld'] ?? 0)),
                if ((data['legacy_trader_fees'] as num? ?? 0) > 0)
                  _metricCard(_s.legacyTraderFee, currency.format(data['legacy_trader_fees'])),
                _metricCard(_s.paid, currency.format(data['total_paid'] ?? 0)),
                _metricCard(_s.settlementDue, currency.format(data['settlement_due'] ?? 0)),
              ]),
              const SizedBox(height: 20),
              Text(_s.feeAssessmentHistory, style: Theme.of(context).textTheme.titleMedium),
              if (assessments.isEmpty) Text(_s.noFeeAssessments),
              for (final row in assessments)
                ListTile(
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: Text('${_s.transaction} ${row['transaction_id'] ?? ''}'),
                  subtitle: Text(row['fee_payer'] != 'household'
                      ? _s.legacyTraderFee
                      : row['booking_type'] == 'society' ? _s.societyBooking : _s.hhHousehold),
                  trailing: Text(currency.format((row['fee_amount'] as num?)?.toDouble() ?? 0)),
                ),
              const SizedBox(height: 20),
              Text(_s.paymentHistory, style: Theme.of(context).textTheme.titleMedium),
              if (payments.isEmpty) Text(_s.noRecordedPayments),
              for (final row in payments)
                ListTile(
                  leading: const Icon(Icons.payments_outlined),
                  title: Text(row['payment_reference'] as String? ?? ''),
                  subtitle: Text(row['reversed'] == true ? _s.reversedStatus : _s.recordedPayment),
                  trailing: Text(currency.format((row['amount'] as num?)?.toDouble() ?? 0)),
                ),
            ],
          );
        },
      );
    }
    if (_page == _Page.inventory) {
      return InventoryWorkspace(key: ValueKey(_revision), dio: _dio);
    }
    if (_page == _Page.market) {
      return DefaultTabController(
        length: 2,
        child: Column(children: [
          TabBar(tabs: [
            Tab(text: _s.priceManagement),
            Tab(text: '${_s.priceReports} / ${_s.priceHistory}'),
          ]),
          Expanded(
              child: TabBarView(children: [
            _IndependentRead(
              key: ValueKey(_revision),
              load: () => _get('/api/prices/published'),
              builder: _publishedPrices,
            ),
            MarketPriceManagement(admin: false, dio: _dio, embedded: true),
          ])),
        ]),
      );
    }
    if (_page == _Page.security) return _scroll([_account()]);
    if (_page == _Page.forecast) {
      return _IndependentRead(
        key: ValueKey(_revision),
        load: () => _get('/api/forecast'),
        builder: _forecast,
      );
    }
    if (_page == _Page.analytics) {
      return _IndependentRead(
        key: ValueKey(_revision),
        load: () => _get('/api/platform/trader/analytics'),
        builder: _analytics,
      );
    }
    return FutureBuilder(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Text(_s.adminFailure));
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final [data, profile, metadata] = snapshot.data!;
        final localities = _rows(metadata['localities']);
        final ready = profile['service_profile_verified'] == true &&
            (profile['service_localities'] as List? ?? []).isNotEmpty &&
            (profile['supported_materials'] as List? ?? []).isNotEmpty;
        final request = profile['service_request'] as _Row?;
        final hints = <Widget>[
          if (!ready)
            _notice(request?['status'] == 'pending'
                ? _s.adminApplications
                : _s.traderLegacyCoverage),
        ];
        return switch (_page) {
          _Page.home => _home(data, profile, localities, hints),
          _Page.opportunities => _scroll([
              ...hints,
              _filters(profile, localities),
              _opportunities(data, localities),
              _pager(data['eligible_count']),
            ]),
          _Page.collections => _scroll([
              _collections(data, localities),
              _pager(data['collection_count']),
            ]),
          _Page.team => _scroll([
              _team(data),
              _pager(data['team_count'], data['pending_invitations'])
            ]),
          _Page.map => _scroll([
              ...hints,
              _filters(profile, localities),
              _map(data, profile, localities)
            ]),
          _Page.profile => _scroll([
              ...hints,
              _profile(profile, localities),
              _coverageRequest(profile, localities),
            ]),
          _ => const SizedBox.shrink(),
        };
      },
    );
  }

  Widget _scroll(List<Widget> children) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          for (final child in children)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: child)
        ],
      );

  Widget _panel(String? title, List<Widget> children, {Widget? action}) => Card(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Color(0xffdbe6da)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (title != null)
                    Text(title,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(
                                fontWeight: FontWeight.w700, color: _forest)),
                  if (action != null) action,
                ]),
            if (title != null) const SizedBox(height: 8),
            ...children,
          ]),
        ),
      );

  Widget _notice(String message) => ListTile(
        tileColor: const Color(0xffeeeedd),
        leading: const Icon(Icons.info_outline),
        title: Text(message),
      );

  Widget _home(
      _Row data, _Row profile, List<_Row> localities, List<Widget> hints) {
    final name =
        (profile['business_name'] ?? profile['full_name'] ?? '').toString();
    final metrics = [
      (_s.collectionOpportunities, data['eligible_count']),
      (_s.traderDeskWorkload, data['active_assignments']),
      (_s.adminActiveCollectors, data['active_collectors']),
      (_s.adminPendingTransactions, data['awaiting_confirmation']),
    ];
    return LayoutBuilder(builder: (context, bounds) {
      final opportunities = _opportunities(data, localities, preview: true);
      final demand = _map(data, profile, localities, preview: true);
      return _scroll([
        Material(
          color: _forest,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(children: [
              Expanded(
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      name.isEmpty
                          ? _s.traderDeskWorkspace
                          : _s.hhGreeting(name),
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(color: Colors.white)),
                  const SizedBox(height: 7),
                  Text(_s.traderDeskWelcome,
                      style: const TextStyle(color: Colors.white)),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xffe2eddf),
                      foregroundColor: _forest,
                    ),
                    onPressed: () => _open(_Page.opportunities),
                    icon: const Icon(Icons.playlist_add_check),
                    label: Text(_s.collectionOpportunities),
                  ),
                ],
              )),
              if (bounds.maxWidth >= 520)
                const SizedBox(
                    width: 185,
                    height: 90,
                    child: HouseholdIllustration(HouseholdScene.collection)),
            ]),
          ),
        ),
        ...hints,
        _panel(_s.commandOperations, [
          Wrap(spacing: 24, runSpacing: 10, children: [
            for (final (label, value) in metrics) Text(_pair(label, value)),
          ]),
        ]),
        if (bounds.maxWidth >= 820)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: opportunities),
            const SizedBox(width: 12),
            Expanded(child: demand),
          ])
        else ...[opportunities, demand],
        _panel(
            _s.traderDeskTeam,
            [
              Wrap(spacing: 20, runSpacing: 8, children: [
                Text(
                    _pair(_s.adminActiveCollectors, data['active_collectors'])),
                Text(_pair(_s.adminInvites, data['pending_invitations'])),
              ]),
            ],
            action: TextButton(
                onPressed: () => _open(_Page.team),
                child: Text(_s.traderDeskTeam))),
        _IndependentRead(
          key: ValueKey(_revision),
          load: () => _get('/api/prices/published'),
          builder: (prices) => _panel(
              _s.traderDeskMarket,
              [
                for (final rate in _rows(prices['prices']).take(4))
                  ListTile(
                      title: Text(
                          bookingMaterialLabel(rate['material_id'].toString())),
                      subtitle: Text(
                          '${_stage(rate['market_stage'])} · ${rate['effective_date']}'),
                      trailing: Text(_s.pricePerKg(_num(rate['rate_per_kg'])))),
                if (_rows(prices['prices']).isEmpty) Text(_s.priceEmpty),
              ],
              action: TextButton(
                  onPressed: () => _open(_Page.market),
                  child: Text(_s.priceHistory))),
        ),
      ]);
    });
  }

  String _pair(String label, Object? value) =>
      '$label · ${value ?? _s.hhHomeUnavailable}';
  String _num(Object? value) => value is num
      ? NumberFormat.decimalPatternDigits(
              locale: Localizations.localeOf(context).languageCode,
              decimalDigits: 2)
          .format(value)
      : _s.hhHomeUnavailable;
  String _local(Object? id, List<_Row> localities) => (localities
              .where((row) => row['locality_id'] == id)
              .firstOrNull?['locality_name'] ??
          id ??
          '')
      .toString();

  String _stage(Object? stage) => switch (stage) {
        'trader_buying' => _s.priceTraderBuying,
        'trader_selling' => _s.priceTraderSelling,
        _ => _s.priceHouseholdBuying,
      };

  String _schedule(_Row row) {
    final value = DateTime.tryParse(row['preferred_date']?.toString() ?? '');
    return [
      if (row['booking_type'] == 'society') _s.societyBooking,
      if (value != null)
        MaterialLocalizations.of(context).formatMediumDate(value),
      if (row['preferred_time_slot'] case final String slot)
        pickupTimeSlot(context, slot),
    ].join(' · ');
  }

  String _materials(_Row row) => (row['materials'] as List? ?? const [])
      .whereType<String>()
      .map(bookingMaterialLabel)
      .join(', ');

  Widget _filters(_Row profile, List<_Row> localities) {
    Widget filter(String title, String? selected, Map<String, String> options,
            ValueChanged<String?> change) =>
        SizedBox(
          width: 185,
          child: DropdownButtonFormField<String>(
            key: ValueKey((title, selected)),
            initialValue: options.containsKey(selected) ? selected : '',
            isExpanded: true,
            decoration: InputDecoration(labelText: title),
            items: [
              DropdownMenuItem(value: '', child: Text(_s.adminAll)),
              for (final entry in options.entries)
                DropdownMenuItem(
                    value: entry.key,
                    child: Text(entry.value, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (value) => setState(() {
              change(value == '' ? null : value);
              _offset = 0;
              _data = _load();
            }),
          ),
        );
    return Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          filter(
              _s.locality,
              _locality,
              {
                for (final id in (profile['service_localities'] as List? ?? [])
                    .whereType<String>())
                  id: _local(id, localities),
              },
              (value) => _locality = value),
          filter(
              _s.traderDeskMaterial,
              _material,
              {
                for (final id in (profile['supported_materials'] as List? ?? [])
                    .whereType<String>())
                  id: bookingMaterialLabel(id),
              },
              (value) => _material = value),
          filter(
              _s.collectionAllSlots,
              _slot,
              {
                for (final slot in ['morning', 'afternoon', 'evening'])
                  slot: pickupTimeSlot(context, slot),
              },
              (value) => _slot = value),
          OutlinedButton.icon(
            icon: const Icon(Icons.event_outlined),
            label: Text(_date ?? _s.adminDate),
            onPressed: () async {
              final day = await showDatePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                  initialDate:
                      DateTime.tryParse(_date ?? '') ?? DateTime.now());
              if (day != null && mounted) {
                setState(() {
                  _date = day.toIso8601String().split('T').first;
                  _offset = 0;
                  _data = _load();
                });
              }
            },
          ),
          if (_date != null)
            IconButton(
              tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
              icon: const Icon(Icons.clear),
              onPressed: () => setState(() {
                _date = null;
                _offset = 0;
                _data = _load();
              }),
            ),
        ]);
  }

  Widget _opportunities(_Row data, List<_Row> localities,
      {bool preview = false}) {
    final rows = _rows(data['opportunities']);
    return _panel(_s.collectionOpportunities, [
      if (rows.isEmpty) Text(_s.adminEmpty),
      for (final row in rows.take(preview ? 3 : rows.length))
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(_local(row['locality_id'], localities)),
          subtitle: Text(
              [row['request_id'], _schedule(row), _materials(row)].join('\n')),
          trailing: IconButton(
            tooltip: _s.collectionAssign,
            icon: const Icon(Icons.person_add_alt_1_outlined),
            onPressed: _busy || data['active_collectors'] == 0
                ? null
                : () => _assign(row, localities),
          ),
        ),
    ]);
  }

  Future<void> _assign(_Row row, List<_Row> localities) async {
    setState(() => _busy = true);
    try {
      final response = await _get('/api/platform/trader/collectors');
      if (!mounted) return;
      final team = _rows(response['collectors']);
      if (team.isEmpty) return;
      String? selected;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                  title: Text(_s.collectionAssign),
                  content: SizedBox(
                      width: 420,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text([
                            row['request_id'],
                            _local(row['locality_id'], localities),
                            _schedule(row),
                            _materials(row)
                          ].join('\n')),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            decoration:
                                InputDecoration(labelText: _s.adminCollectors),
                            items: [
                              for (final item in team)
                                DropdownMenuItem(
                                    value: item['user_id'].toString(),
                                    child: Text(
                                        _pair(item['full_name'].toString(),
                                            item['active_assigned_jobs']),
                                        overflow: TextOverflow.ellipsis))
                            ],
                            onChanged: (value) =>
                                update(() => selected = value),
                          ),
                        ],
                      )),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(MaterialLocalizations.of(context)
                            .cancelButtonLabel)),
                    FilledButton(
                        onPressed: selected == null
                            ? null
                            : () => Navigator.pop(context, true),
                        child: Text(_s.collectionAssign)),
                  ],
                )),
      );
      if (confirmed == true && mounted) {
        await _dio.post<void>(
            '/api/pickups/${Uri.encodeComponent(row['request_id'].toString())}/assignment',
            data: {'collector_id': selected});
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_s.adminFailure)));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _data = _load();
        });
      }
    }
  }

  Widget _pager(Object? count, [Object? other]) => Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          IconButton(
              tooltip: _s.adminPrevious,
              icon: const Icon(Icons.chevron_left),
              onPressed: _offset == 0
                  ? null
                  : () => setState(() {
                        _offset -= 25;
                        _data = _load();
                      })),
          IconButton(
              tooltip: _s.adminNext,
              icon: const Icon(Icons.chevron_right),
              onPressed: [count, other]
                      .whereType<int>()
                      .any((total) => total > _offset + 25)
                  ? () => setState(() {
                        _offset += 25;
                        _data = _load();
                      })
                  : null),
        ],
      );

  Widget _collections(_Row data, List<_Row> localities) {
    final rows = _rows(data['collections']);
    final team = _rows(data['team']);
    return _panel(_s.traderDeskAssigned, [
      if (rows.isEmpty) Text(_s.adminEmpty),
      for (final row in rows)
        ExpansionTile(
          title: Text(_local(row['locality_id'], localities)),
          subtitle: Text(_pair(
              _schedule(row),
              recordStatus(
                  context,
                  (row['transaction'] as _Row?)?['status'] ??
                      (row['status'] == 'pending'
                          ? 'assigned'
                          : row['status'])))),
          children: [
            ListTile(
                title: Text(row['request_id'].toString()),
                subtitle: Text(_materials(row))),
            ListTile(
                title: Text(_s.adminCollectors),
                subtitle: Text((team
                            .where((person) =>
                                person['user_id'] ==
                                row['assigned_collector_id'])
                            .firstOrNull?['full_name'] ??
                        row['assigned_collector_id'] ??
                        '')
                    .toString())),
            if (row['transaction'] case final _Row tx) ...[
              ListTile(
                  title: Text('${_s.grossScrapValue} ₹${_num(tx['amount'])}'),
                  subtitle: Text([
                    tx['weighed_at']?.toString() ?? '',
                    if (tx['household_payout'] is num)
                      '${_s.convenienceFee} ₹${_num(tx['convenience_fee'])} · '
                      '${_s.netPayout} ₹${_num(tx['household_payout'])}',
                  ].join('\n'))),
              for (final line in _rows(tx['materials']))
                ListTile(
                    title: Text(
                        bookingMaterialLabel(line['material_type'].toString())),
                    subtitle: Text(
                        '${_s.collectionWeightValue(_num(line['actual_weight_kg']))} · ${_s.pricePerKg(_num(line['agreed_rate_per_kg']))}')),
            ],
          ],
        ),
    ]);
  }

  Widget _team(_Row data) {
    final team = _rows(data['team']);
    final invites = _rows(data['invitations']);
    return Column(children: [
      _panel(
          _s.traderDeskTeam,
          [
            TextField(
              decoration: InputDecoration(
                  labelText: _s.fullName, prefixIcon: const Icon(Icons.search)),
              onChanged: (value) =>
                  setState(() => _teamSearch = value.trim().toLowerCase()),
            ),
            if (team.isEmpty) Text(_s.adminEmpty),
            for (final person in team.where((p) =>
                p['full_name'].toString().toLowerCase().contains(_teamSearch)))
              ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(person['full_name'].toString()),
                  subtitle: Text(_pair(
                      _s.traderDeskWorkload, person['active_assigned_jobs'])),
                  trailing: Text(person['status'] == 'active'
                      ? _s.adminActive
                      : person['status'] == 'suspended'
                          ? _s.adminSuspended
                          : _s.hhHomeUnavailable)),
          ],
          action: TextButton.icon(
              icon: const Icon(Icons.person_add_alt_outlined),
              label: Text(_s.adminInvite),
              onPressed: () async {
                await showDialog<bool>(
                    context: context,
                    builder: (_) => ManagedInvitationDialog(
                          copyCode: true,
                          submit: (payload) async => (await _dio.post<_Row>(
                                  '/api/auth/collector/invitations',
                                  data: payload))
                              .data!,
                        ));
                if (mounted) _reload();
              })),
      _panel(_s.adminInvites, [
        if (invites.isEmpty) Text(_s.adminEmpty),
        for (final invite in invites)
          ListTile(
              title: Text(invite['full_name'].toString()),
              subtitle: Text(invite['valid_until']?.toString() ?? ''),
              trailing: Text(_s.hhPending)),
      ]),
    ]);
  }

  Widget _map(_Row data, _Row profile, List<_Row> localities,
      {bool preview = false}) {
    final demand = _rows(data['demand']);
    final clusters = _rows(data['clusters']);
    final demandById = {
      for (final row in demand) row['locality_id']: row['requests']
    };
    final layer = preview ? 0 : _layer;
    final coverage = profile['service_profile_verified'] == true
        ? profile['service_localities'] as List? ?? const []
        : const [];
    Color intensity(int count) => count >= 7
        ? const Color(0xff8c3623)
        : count >= 3
            ? const Color(0xff8a580d)
            : _forest;
    CollectionMapPoint? point(_Row row, String label, {int? count}) {
      final lat = row['latitude'];
      final lng = row['longitude'];
      if (lat is! num ||
          lng is! num ||
          !(lat.abs() <= 90 && lng.abs() <= 180)) {
        return null;
      }
      return CollectionMapPoint(LatLng(lat.toDouble(), lng.toDouble()), label,
          count: count, color: count == null ? null : intensity(count));
    }

    final cells = _rows(data['demand_cells']);
    CollectionMapPoint? cellPoint(_Row row) {
      final south = row['south'], west = row['west'];
      final north = row['north'], east = row['east'], count = row['requests'];
      if (south is! num ||
          west is! num ||
          north is! num ||
          east is! num ||
          count is! int) {
        return null;
      }
      final polygon = [
        LatLng(south.toDouble(), west.toDouble()),
        LatLng(south.toDouble(), east.toDouble()),
        LatLng(north.toDouble(), east.toDouble()),
        LatLng(north.toDouble(), west.toDouble()),
      ];
      return CollectionMapPoint(LatLng((south + north) / 2, (west + east) / 2),
          _pair(_s.traderDemandGrid, count),
          cell: polygon, color: intensity(count), count: count);
    }

    final points = [
      if (layer == 0)
        for (final row in cells) cellPoint(row),
      if ((layer == 0 && cells.isEmpty) || layer == 1)
        for (final row in localities)
          if (row['active'] != false &&
              (layer == 0
                  ? demandById.containsKey(row['locality_id'])
                  : coverage.contains(row['locality_id'])))
            point(
                row,
                layer == 0
                    ? _pair(row['locality_name'].toString(),
                        demandById[row['locality_id']])
                    : row['locality_name'].toString(),
                count:
                    layer == 0 ? demandById[row['locality_id']] as int? : null),
      if (layer == 3)
        for (final cluster in clusters)
          for (final locality in localities)
            if ((cluster['localities'] as List? ?? []).firstOrNull ==
                locality['locality_id'])
              point(locality,
                  _pair(cluster['_id'].toString(), cluster['requests']),
                  count: cluster['requests'] as int?),
      if (layer == 2)
        for (final row in _rows(data['assigned_map'] ?? data['collections']))
          point(
              row,
              [
                _local(row['locality_id'], localities),
                row['request_id'],
                _schedule(row),
                _rows(data['team'])
                        .where((person) =>
                            person['user_id'] == row['assigned_collector_id'])
                        .firstOrNull?['full_name'] ??
                    row['assigned_collector_id'],
                recordStatus(
                    context,
                    (row['transaction'] as _Row?)?['status'] ??
                        (row['status'] == 'pending'
                            ? 'assigned'
                            : row['status'])),
              ].whereType<String>().join(' · ')),
    ].nonNulls.toList();
    return _panel(
        preview ? _s.collectionIntelligence : null,
        [
          if (!preview)
            Wrap(spacing: 6, children: [
              for (final (index, title) in [
                _s.traderDeskDemand,
                _s.traderDeskCoverage,
                _s.traderDeskAssigned,
                _s.collectionClusters
              ].indexed)
                ChoiceChip(
                    label: Text(title),
                    selected: layer == index,
                    onSelected: (_) => setState(() => _layer = index)),
            ]),
          if (layer == 0) ...[
            Text(cells.isEmpty
                ? _s.inventoryLocalityDemand
                : _s.traderDemandGrid),
            Wrap(spacing: 14, children: [
              for (final (count, label) in [(1, '1–2'), (3, '3–6'), (7, '7+')])
                Chip(
                  avatar: Icon(Icons.circle, color: intensity(count), size: 12),
                  label: Text(label),
                ),
            ]),
          ],
          if (data['refreshed_at'] case final String stamp)
            Text(MaterialLocalizations.of(context).formatTimeOfDay(
              TimeOfDay.fromDateTime(
                  DateTime.tryParse(stamp)?.toLocal() ?? DateTime.now()),
            )),
          if (layer == 3 && data['unclustered_count'] is int)
            Text(_pair(_s.intelUnclustered, data['unclustered_count'])),
          if (layer == 3 && data['noise_count'] is int)
            Text(_pair(_s.intelNoise, data['noise_count'])),
          const SizedBox(height: 8),
          SizedBox(
              height: preview ? 230 : 360,
              child: CollectionMap(pickups: const [], points: points)),
          if (layer == 3) ...[
            Text(data['clustered_at'] == null
                ? _s.intelNoRun
                : _s.collectionLocalityPoints),
            if (data['clustered_at'] != null && clusters.isEmpty)
              Text(_s.adminEmpty),
            for (final cluster in clusters)
              ListTile(
                title:
                    Text(_pair(cluster['_id'].toString(), cluster['requests'])),
                subtitle: Text([
                  (cluster['localities'] as List? ?? const [])
                      .map((id) => _local(id, localities))
                      .join(', '),
                  (cluster['materials'] as List? ?? const [])
                      .whereType<List>()
                      .expand((items) => items.whereType<String>())
                      .toSet()
                      .map(bookingMaterialLabel)
                      .join(', '),
                  (cluster['dates'] as List? ?? const [])
                      .whereType<String>()
                      .join(', '),
                  (cluster['slots'] as List? ?? const [])
                      .whereType<String>()
                      .map((slot) => pickupTimeSlot(context, slot))
                      .join(', '),
                ].where((text) => text.isNotEmpty).join(' · ')),
              ),
          ],
          if (layer == 0 && !preview)
            ExpansionTile(
              title: Text(_s.intelMaterialDemand),
              children: [
                for (final row in _rows(data['material_demand']))
                  ListTile(
                      title: Text(bookingMaterialLabel(row['_id'].toString())),
                      trailing: Text(row['requests'].toString())),
              ],
            ),
          if (layer != 3 && points.isEmpty) Text(_s.adminEmpty),
          if (layer == 0)
            for (final row in demand.take(preview ? 4 : demand.length))
              ListTile(
                  dense: true,
                  title: Text(_local(row['locality_id'], localities)),
                  trailing: Text(row['requests'].toString())),
        ],
        action: preview
            ? TextButton(
                onPressed: () => _open(_Page.map),
                child: Text(_s.collectionIntelligence))
            : null);
  }

  Widget _publishedPrices(_Row data) {
    final prices = _rows(data['prices']);
    return _scroll([
      _notice(_s.priceIndicative),
      for (final stage in [
        'household_buying',
        'trader_buying',
        'trader_selling'
      ])
        _panel(_stage(stage), [
          if (!prices.any((row) => row['market_stage'] == stage))
            Text(_s.priceEmpty),
          for (final row in prices.where((row) => row['market_stage'] == stage))
            ListTile(
              title: Text(bookingMaterialLabel(row['material_id'].toString())),
              subtitle: Text([
                row['quality_grade'],
                row['locality_id'],
                row['effective_date'],
                row['source_name'],
                _s.platformVerified,
              ].whereType<String>().join(' · ')),
              trailing: Text(_s.pricePerKg(_num(row['rate_per_kg']))),
            ),
        ]),
    ]);
  }

  Widget _forecast(_Row data) {
    final localities = _rows(data['localities']);
    final materials = _rows(data['materials']);
    const quantity = 'predicted_collection_kg_next_7_days';
    final totals = <String, num>{};
    for (final row in localities) {
      final amount = row[quantity];
      if (amount is! num) continue;
      final period =
          '${row['forecast_week_start']} – ${row['forecast_week_end']}';
      totals.update(period, (total) => total + amount, ifAbsent: () => amount);
    }
    final periods = {
      for (final row in [...localities, ...materials])
        if (row['forecast_week_start'] != null &&
            row['forecast_week_end'] != null)
          '${row['forecast_week_start']} – ${row['forecast_week_end']}',
    };
    return _scroll([
      _notice(_s.collectionDemo),
      if (periods.isNotEmpty) Text(periods.join('\n')),
      if (localities.isNotEmpty &&
          localities.every((row) {
            final end =
                DateTime.tryParse(row['forecast_week_end']?.toString() ?? '');
            return end != null &&
                end.isBefore(DateUtils.dateOnly(DateTime.now()));
          }))
        Text(_s.intelHistoricalForecast),
      Text(_s.intelWeeklyOnly),
      for (final entry in totals.entries)
        ListTile(
            title: Text(_s.intelForecastTotal),
            subtitle: Text(entry.key),
            trailing: Text(_s.collectionWeightValue(_num(entry.value)))),
      _bars(_s.intelLocalityForecast, localities, 'locality_id', quantity),
      _bars(_s.intelMaterialForecast, materials, 'material_type', quantity),
      _panel(
          _s.intelForecastTable,
          [
            for (final row
                in (localities.where((row) => row[quantity] is num).toList()
                  ..sort((a, b) => _forecastAscending
                      ? (a[quantity] as num).compareTo(b[quantity] as num)
                      : (b[quantity] as num).compareTo(a[quantity] as num))))
              ListTile(
                  title: Text(row['locality_id'].toString()),
                  subtitle: Text(
                      '${row['forecast_week_start']} – ${row['forecast_week_end']}'),
                  trailing:
                      Text(_s.collectionWeightValue(_num(row[quantity])))),
          ],
          action: IconButton(
            tooltip: _s.intelForecastTable,
            icon: Icon(
                _forecastAscending ? Icons.arrow_upward : Icons.arrow_downward),
            onPressed: () =>
                setState(() => _forecastAscending = !_forecastAscending),
          )),
    ]);
  }

  Widget _analytics(_Row data) {
    final confirmed = _rows(data['confirmed']).firstOrNull;
    return _scroll([
      _panel(_s.traderDeskAnalytics, [
        ListTile(
            title: Text(_s.hhHomeCollections),
            trailing: Text((confirmed?['count'] ?? 0).toString())),
        ListTile(
            title: Text(_s.commandRecovered),
            trailing:
                Text(_s.collectionWeightValue(_num(confirmed?['kg'] ?? 0)))),
        ListTile(
            title: Text(_s.traderDeskPayout),
            trailing:
                Text(_s.hhDecisionTotal(_num(confirmed?['payout'] ?? 0)))),
        for (final row in _rows(data['statuses']))
          ListTile(
              title: Text(recordStatus(context, row['_id'])),
              trailing: Text(row['count'].toString())),
      ]),
      _bars(_s.traderDeskMaterial, _rows(data['materials']), '_id', 'kg'),
      _bars(_s.locality, _rows(data['localities']), '_id', 'kg'),
      _bars(_s.adminCollectors, _rows(data['collectors']), '_id', 'kg'),
      _bars(_s.traderDeskWeekly, _rows(data['weekly']), '_id', 'kg'),
      _bars(_s.traderDeskMonthly, _rows(data['monthly']), '_id', 'kg'),
    ]);
  }

  Widget _bars(String title, List<_Row> rows, String name, String value) {
    final sorted = rows.where((row) => row[value] is num).toList()
      ..sort((a, b) => (b[value] as num).compareTo(a[value] as num));
    final max = sorted.firstOrNull?[value] as num? ?? 0;
    return _panel(title, [
      if (sorted.isEmpty) Text(_s.adminEmpty),
      for (final row in sorted)
        ListTile(
          title: Text(row[name].toString()),
          subtitle: LinearProgressIndicator(
              value:
                  max <= 0 ? 0 : ((row[value] as num) / max).clamp(0.0, 1.0)),
          trailing: Text(_s.collectionWeightValue(_num(row[value]))),
        ),
    ]);
  }

  Widget _coverageRequest(_Row profile, List<_Row> localities) {
    final request = profile['service_request'] as _Row?;
    final state = request?['status'];
    return _panel(_s.inventoryCoverageRequest, [
      if (state != null)
        Text(switch (state) {
          'pending' => _s.adminApplications,
          'approved' => _s.platformVerified,
          _ => _s.adminRejected,
        }),
      if (request?['reason'] case final String reason when reason.isNotEmpty)
        Text(reason),
      if (state != 'pending')
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(
            onPressed: () => _submitCoverage(profile, localities),
            child: Text(_s.inventoryCoverageRequest),
          ),
        ),
    ]);
  }

  Future<void> _submitCoverage(_Row profile, List<_Row> localities) async {
    try {
      final catalog = await _get('/api/platform/materials');
      if (!mounted) return;
      final places = (profile['service_localities'] as List? ?? [])
          .whereType<String>()
          .toSet();
      final materials = (profile['supported_materials'] as List? ?? [])
          .whereType<String>()
          .toSet();
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(builder: (context, update) {
          Widget checks(String title, List<_Row> options, Set<String> values,
                  String id, String name) =>
              ExpansionTile(title: Text(title), children: [
                for (final row
                    in options.where((item) => item['active'] != false))
                  CheckboxListTile(
                    title: Text(row[name].toString()),
                    value: values.contains(row[id]),
                    onChanged: (checked) => update(() {
                      if (checked == true) {
                        values.add(row[id].toString());
                      } else {
                        values.remove(row[id]);
                      }
                    }),
                  ),
              ]);
          return AlertDialog(
            scrollable: true,
            title: Text(_s.inventoryCoverageRequest),
            content: SizedBox(
                width: 440,
                child: Column(children: [
                  checks(_s.locality, localities, places, 'locality_id',
                      'locality_name'),
                  checks(_s.traderDeskMaterial, _rows(catalog['materials']),
                      materials, 'material_id', 'label'),
                ])),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                      MaterialLocalizations.of(context).cancelButtonLabel)),
              FilledButton(
                  onPressed: places.isEmpty || materials.isEmpty
                      ? null
                      : () => Navigator.pop(context, true),
                  child: Text(_s.inventoryCoverageRequest)),
            ],
          );
        }),
      );
      if (accepted != true || !mounted) return;
      await _dio.post<void>('/api/platform/trader/service-request', data: {
        'service_localities': places.toList(),
        'supported_materials': materials.toList(),
      });
      if (mounted) _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_s.adminFailure)));
      }
    }
  }

  Widget _profile(_Row profile, List<_Row> localities) =>
      _panel(_s.traderDeskProfile, [
        for (final (label, value) in [
          (_s.fullName, profile['full_name']),
          (_s.traderDeskProfile, profile['business_name']),
          (_s.businessAddress, profile['business_address']),
          (
            _s.adminServiceProfile,
            profile['service_profile_verified'] == true
                ? _s.platformVerified
                : _s.hhHomeUnavailable
          ),
          (
            _s.locality,
            (profile['service_localities'] as List? ?? [])
                .map((id) => _local(id, localities))
                .join(', ')
          ),
          (
            _s.traderDeskMaterial,
            (profile['supported_materials'] as List? ?? [])
                .whereType<String>()
                .map(bookingMaterialLabel)
                .join(', ')
          ),
        ])
          ListTile(
              title: Text(label),
              subtitle: Text(value?.toString().isNotEmpty == true
                  ? value.toString()
                  : _s.hhHomeUnavailable)),
      ]);

  Widget _account() => _panel(_s.adminAccount, [
        if (widget.session.user?['full_name'] case final String name)
          ListTile(title: Text(name)),
        if (widget.session.user?['mobile'] case final String mobile)
          ListTile(title: Text(mobile)),
        if (widget.session.user?['phone_verified'] == true)
          ListTile(title: Text(_s.platformVerified)),
        Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
                icon: const Icon(Icons.logout),
                label: Text(_s.adminSignOut),
                onPressed: _busy
                    ? null
                    : () async {
                        setState(() => _busy = true);
                        try {
                          await widget.session.signOut();
                        } catch (_) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(_s.adminFailure)));
                          }
                        } finally {
                          if (mounted) setState(() => _busy = false);
                        }
                      })),
      ]);
}

class _IndependentRead extends StatefulWidget {
  const _IndependentRead(
      {super.key, required this.load, required this.builder});
  final Future<_Row> Function() load;
  final Widget Function(_Row) builder;
  @override
  State<_IndependentRead> createState() => _IndependentReadState();
}

class _IndependentReadState extends State<_IndependentRead> {
  late final _data = widget.load();
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _data,
        builder: (context, state) {
          if (state.hasError) {
            return Center(
                child: Text(AppLocalizations.of(context).adminFailure));
          }
          if (!state.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return widget.builder(state.data!);
        },
      );
}
