import '../trader/inventory_workspace.dart';
import 'admin_analytics.dart';
import 'collection_intelligence.dart';
import '../prices/market_price_management.dart';
import '../prices/daily_price_editor.dart';
import '../household/screens/prices/scrap_price_board_sheet.dart';
import '../household/services/household_api_service.dart';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

import '../../features/auth/services/session_controller.dart';
import '../../l10n/app_localizations.dart';
import 'admin_api.dart';
import 'platform_settings.dart';
import 'account_actions.dart';
import 'managed_invitation_dialog.dart';
import 'revenue_rewards_view.dart';

enum _Section {
  overview,
  users,
  traders,
  collectors,
  invitations,
  pickups,
  prices,
  intelligence,
  materials,
  localities,
  ewaste,
  reports,
  inventory,
  marketIntelligence,
  predictive,
  performance,
  quality,
  account,
  revenue,
  rewards
}

typedef _Destination = ({
  String label,
  IconData icon,
  String? capability,
  bool usesPlatform,
  WidgetBuilder? page,
});

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key, required this.session, this.api});

  final SessionController session;
  final AdminApi? api;

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  static const _forest = Color(0xff153b2d);
  static const _paper = Color(0xfff5f7f2);
  static const _pageSize = 25;
  late final _api = widget.api ?? AdminApi();
  late Future<Map<String, dynamic>> _capabilities = _api.read('capabilities');
  Future<Map<String, dynamic>>? _data;
  final _search = TextEditingController();
  bool _sidebarCollapsed = false;
  bool _showActivity = false;
  _Section _section = _Section.overview;
  String? _role;
  String? _status;
  String? _trader;
  String? _pickupLocality;
  String? _pickupAssignment;
  late final _pickupLocalities = _api.readPlatform("localities");
  int _offset = 0;
  bool _signingOut = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _select(_Section section) {
    setState(() {
      _section = section;
      _showActivity = false;
      _offset = 0;
      _status = null;
      _role = null;
      _trader = null;
      _pickupLocality = null;
      _pickupAssignment = null;
      _search.clear();
      _data = null;
    });
  }

  Future<Map<String, dynamic>> _load() {
    final query = <String, dynamic>{'offset': _offset, 'limit': _pageSize};
    return switch (_section) {
      _Section.overview => _api.read('overview'),
      _Section.invitations => _api.read('invitations', query),
      _Section.pickups => _api.readPlatform('admin/pickups', {
          ...query,
          if (_pickupLocality != null) 'locality_id': _pickupLocality,
          if (_pickupAssignment != null) 'assignment_state': _pickupAssignment,
          if (_status != null) 'status': _status,
        }),
      _ => _api.read('users', {
          ...query,
          'search': _search.text.trim(),
          if (_status != null) 'status': _status,
          if (_trader != null) 'trader_id': _trader,
          if (_section == _Section.traders) 'role': 'trader',
          if (_section == _Section.collectors) 'role': 'collector',
          if (_section == _Section.users && _role != null) 'role': _role,
        }),
    };
  }

  void _reload([int? offset]) => setState(() {
        if (offset != null) _offset = offset;
        _data = _load();
      });

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      await widget.session.signOut();
    } catch (_) {
      // SessionController clears local credentials before remote revocation.
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  String _roleLabel(AppLocalizations s, String role) => switch (role) {
        'household' => s.hhHousehold,
        'trader' => s.adminTraders,
        'collector' => s.adminCollectors,
        'admin' => s.adminTitle,
        _ => role,
      };

  String _statusLabel(AppLocalizations s, String status) => switch (status) {
        'active' || 'activated' => s.adminActive,
        'pending_approval' => s.adminApplications,
        'pending' => s.hhPending,
        'pending_phone' => s.hhPending,
        'rejected' => s.adminRejected,
        'suspended' => s.adminSuspended,
        'expired' => s.adminExpired,
        'completed' => s.hhCompleted,
        'cancelled' => s.hhCancelled,
        _ => status,
      };

  Future<void> _review(String userId, bool approve) async {
    final s = AppLocalizations.of(context);
    var reason = '';
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(approve ? s.adminApprove : s.adminReject),
        content: approve
            ? null
            : TextField(
                onChanged: (value) => reason = value,
                maxLength: 500,
                maxLines: 3,
                decoration: InputDecoration(labelText: s.adminReason),
              ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
          FilledButton(
              onPressed: () {
                if (approve || reason.trim().isNotEmpty) {
                  Navigator.pop(context, true);
                }
              },
              child: Text(approve ? s.adminApprove : s.adminReject)),
        ],
      ),
    );
    final text = reason.trim();
    if (accepted != true || !mounted) return;
    try {
      await _api.write(
          'traders/${Uri.encodeComponent(userId)}/${approve ? 'approve' : 'reject'}',
          approve ? null : {'reason': text});
      if (mounted) _reload();
    } on DioException {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.adminFailure)));
      }
    }
  }

  Future<void> _openDetails(Map<String, dynamic> row) async {
    final s = AppLocalizations.of(context);
    final isTrader =
        row['role'] == 'trader' && _section != _Section.invitations;
    final fields = <String, String>{
      'mobile': s.mobileNumber,
      'business_name': s.businessName,
      'business_address': s.businessAddress,
      'created_at': s.adminRegistered,
      'valid_until': s.adminExpired,
      'rejection_reason': s.adminReason,
      if (row['trader_name'] != null)
        'trader_name': s.adminTeam
      else
        'invited_by_user_id': s.adminTeam,
      'locality_id': s.hhLocality,
      'materials': s.hhMaterialsStep,
      'preferred_date': s.adminDate,
      'service_localities': s.hhLocality,
      'supported_materials': s.hhMaterialsStep,
      'collector_name': s.adminCollectors,
      'assigned_collector_id': s.adminCollectors,
      'preferred_time_slot': s.collectionAllSlots,
      'transaction_status': s.adminPendingTransactions,
      'assigned_by_user_id': s.adminAssignedBy,
      'assigned_at': s.hhAssigned,
      'activated_at': s.adminActive,
    };
    final decision = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_title(row)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_statusLabel(s, row['status']?.toString() ?? '')),
              for (final entry in fields.entries)
                if (row[entry.key] case final value?)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                        '${entry.value}\n${value is List ? value.join(', ') : value}'),
                  ),
            ],
          ),
        ),
        actions: [
          if (isTrader && row['status'] == 'pending_approval') ...[
            TextButton(
                onPressed: () => Navigator.pop(context, 'reject'),
                child: Text(s.adminReject)),
            if (row['phone_verified'] == true)
              FilledButton(
                  onPressed: () => Navigator.pop(context, 'approve'),
                  child: Text(s.adminApprove)),
          ],
          if (row['role'] != null &&
              row['role'] != 'admin' &&
              ['active', 'suspended'].contains(row['status']) &&
              _section != _Section.invitations)
            TextButton(
              onPressed: () => Navigator.pop(context, 'status'),
              child: Text(row['status'] == 'active'
                  ? s.adminSuspendUser
                  : s.adminReactivateUser),
            ),
          if (isTrader && row['status'] == 'active')
            TextButton(
              onPressed: () => Navigator.pop(context, 'service'),
              child: Text(s.adminServiceProfile),
            ),
          if (isTrader && row['status'] == 'active')
            TextButton(
                onPressed: () => Navigator.pop(context, 'team'),
                child: Text(s.adminTeam)),
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).closeButtonLabel)),
        ],
      ),
    );
    if (!mounted) return;
    if (decision == 'team') {
      _select(_Section.collectors);
      setState(() => _trader = row['user_id'] as String);
    } else if (decision == 'status' || decision == 'service') {
      final changed = decision == 'status'
          ? await changeAccountStatus(context, _api, row)
          : await configureServiceProfile(context, _api, row);
      if (changed && mounted) _reload();
    } else if (decision != null) {
      await _review(row['user_id'] as String, decision == 'approve');
    }
  }

  String _title(Map<String, dynamic> row) =>
      (row['full_name'] ?? row['request_id'] ?? row['mobile'] ?? '').toString();

  Future<void> _invite(bool trader) async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => ManagedInvitationDialog(
        traderInvitation: trader,
        catalogApi: trader ? _api : null,
        teamApi: trader ? null : _api,
        submit: (data) =>
            _api.write('${trader ? 'trader' : 'collector'}/invitations', data),
      ),
    );
    if (created == true && mounted) _reload(0);
  }

  Map<_Section, _Destination> _destinations(
    AppLocalizations s,
    Map<String, dynamic> capabilities,
  ) {
    _Destination entry(
      String label,
      IconData icon, {
      String? capability,
      bool usesPlatform = false,
      WidgetBuilder? page,
    }) =>
        (
          label: label,
          icon: icon,
          capability: capability,
          usesPlatform: usesPlatform,
          page: page
        );

    _Destination settings(
            String label, IconData icon, AdminPlatformSection section,
            {String capability = 'accounts'}) =>
        entry(
          label,
          icon,
          capability: capability,
          usesPlatform: true,
          page: (_) =>
              PlatformSettings(api: _api, section: section, embedded: true),
        );

    return {
      _Section.overview: entry(s.adminOverview, Icons.space_dashboard_outlined,
          capability: 'accounts'),
      _Section.users: entry(s.adminUserManagement, Icons.group_outlined,
          capability: 'accounts'),
      _Section.traders: entry(
          s.adminTraderManagement, Icons.storefront_outlined,
          capability: 'accounts'),
      _Section.collectors: entry(
          s.adminCollectorManagement, Icons.local_shipping_outlined,
          capability: 'accounts'),
      _Section.pickups: entry(
          s.adminPickupManagement, Icons.inventory_2_outlined,
          capability: 'pickups', usesPlatform: true),
      _Section.prices: entry(s.priceManagement, Icons.price_change_outlined,
          capability: 'prices',
          usesPlatform: true,
          page: (_) => DailyPriceEditor(dio: _api.dio, embedded: true)),
      _Section.intelligence: entry(s.commandGeospatial, Icons.map_outlined,
          capability: 'pickups', usesPlatform: true),
      _Section.materials: settings(s.adminMaterialManagement,
          Icons.category_outlined, AdminPlatformSection.materials),
      _Section.localities: settings(s.adminLocalityManagement,
          Icons.place_outlined, AdminPlatformSection.localities),
      _Section.ewaste: settings(s.adminEwasteManagement,
          Icons.devices_other_outlined, AdminPlatformSection.partners),
      _Section.reports: settings(s.commandCollections, Icons.bar_chart_outlined,
          AdminPlatformSection.reports,
          capability: 'reports'),
      _Section.inventory: entry(
        s.inventoryMonitor,
        Icons.inventory_2_outlined,
        capability: 'reports',
        usesPlatform: true,
        page: (_) => InventoryWorkspace(dio: _api.dio, admin: true),
      ),
      _Section.marketIntelligence: entry(
        s.priceMarketIntelligence,
        Icons.insights_outlined,
        capability: 'prices',
        usesPlatform: true,
        page: (_) => MarketPriceManagement(
            admin: true,
            dio: _api.dio,
            startWithHistory: true,
            analyticsOnly: true,
            embedded: true),
      ),
      _Section.predictive: entry(s.commandPredictive, Icons.timeline_outlined,
          capability: 'pickups',
          usesPlatform: true,
          page: (_) => AdminAnalytics(api: _api, mode: AnalyticsMode.forecast)),
      _Section.performance: entry(
          s.commandPerformance, Icons.query_stats_outlined,
          capability: 'pickups',
          usesPlatform: true,
          page: (_) => AdminAnalytics(
              api: _api,
              mode: AnalyticsMode.performance,
              canViewClusters: capabilities['clusters'] == true)),
      _Section.quality: entry(s.commandQuality, Icons.fact_check_outlined,
          capability: 'accounts',
          usesPlatform: true,
          page: (_) => AdminAnalytics(api: _api, mode: AnalyticsMode.quality)),
      _Section.invitations:
          entry(s.adminInvites, Icons.mail_outline, capability: 'accounts'),
      _Section.revenue: entry(
          'Revenue Management', Icons.account_balance_outlined,
          capability: 'revenue',
          page: (_) => RevenueRewardsView(
              api: _api,
              rewards: false,
              canManage: capabilities['revenueManage'] == true)),
      _Section.rewards: entry(
          'Rewards Management', Icons.card_giftcard_outlined,
          capability: 'rewards',
          page: (_) => RevenueRewardsView(
              api: _api,
              rewards: true,
              canManage: capabilities['rewardsManage'] == true)),
      _Section.account: entry(s.adminAccount, Icons.account_circle_outlined),
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    return FutureBuilder(
      future: _capabilities,
      builder: (context, snapshot) {
        final capabilities = snapshot.data ?? const <String, dynamic>{};
        final platformAvailable = const ['prices', 'clusters', 'reports']
            .every((key) => capabilities[key] is bool);
        final destinations = _destinations(s, capabilities);
        final current = destinations[_section]!;
        String? unavailable(_Destination destination) {
          if (snapshot.data == null) return s.adminFailure;
          if (destination.usesPlatform && !platformAvailable) {
            return s.adminPlatformUnavailable;
          }
          final capability = destination.capability;
          if (capability != null && capabilities[capability] != true) {
            return s.adminModuleRestricted;
          }
          return null;
        }

        Widget navigation({required bool drawer}) {
          final collapsed = !drawer && _sidebarCollapsed;
          final groups = {
            s.commandIntelligence: [
              _Section.overview,
              _Section.intelligence,
              _Section.predictive,
              _Section.marketIntelligence,
              _Section.reports,
              _Section.inventory,
              _Section.performance
            ],
            s.commandOperations: [
              _Section.users,
              _Section.traders,
              _Section.collectors,
              _Section.pickups,
              _Section.prices
            ],
            s.commandPlatform: [
              _Section.materials,
              _Section.localities,
              _Section.ewaste,
              _Section.invitations,
              _Section.quality,
              _Section.revenue,
              _Section.rewards,
          ],
            s.commandSettings: [_Section.account],
          };
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                  child: Row(children: [
                    const Icon(Icons.eco_outlined, color: Color(0xffa8c5a0)),
                    if (!collapsed) ...[
                      const SizedBox(width: 10),
                      const Expanded(
                          child: Text('ScrapWise',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold))),
                    ],
                  ]),
                ),
                Expanded(
                    child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(children: [
                    for (final group in groups.entries) ...[
                      if (!collapsed)
                        Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                              16, 14, 12, 5),
                          child: Text(group.key,
                              style: const TextStyle(
                                  color: Color(0xffcadacb),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600)),
                        ),
                      for (final section in group.value)
                        Tooltip(
                            message: destinations[section]!.label,
                            child: ListTile(
                              key: ValueKey('admin-nav-${section.name}'),
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: collapsed ? 12 : 16),
                              minLeadingWidth: 22,
                              dense: true,
                              visualDensity: VisualDensity.compact,
                              textColor: Colors.white,
                              iconColor: const Color(0xffc8dfcd),
                              selected: _section == section,
                              selectedColor: Colors.white,
                              selectedTileColor: const Color(0xff287a52),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8)),
                              leading:
                                  Icon(destinations[section]!.icon, size: 19),
                              title: collapsed
                                  ? null
                                  : Text(destinations[section]!.label),
                              trailing: collapsed ||
                                      unavailable(destinations[section]!) ==
                                          null ||
                                      section == _Section.account
                                  ? null
                                  : const Icon(Icons.lock_outline, size: 15),
                              onTap: () {
                                if (drawer) Navigator.of(context).pop();
                                _select(section);
                              },
                            )),
                    ],
                  ]),
                )),
                if (!collapsed)
                  ListTile(
                      dense: true,
                      textColor: Colors.white,
                      iconColor: Colors.white,
                      leading: const Icon(Icons.logout, size: 18),
                      title: Text(s.adminSignOut),
                      onTap: _signingOut ? null : _signOut),
              ]);
        }

        return LayoutBuilder(builder: (context, bounds) {
          final compact = bounds.maxWidth < 850;
          final loading = snapshot.connectionState != ConnectionState.done;
          final message = unavailable(current);
          final Widget content;
          if (_section == _Section.account) {
            content = _account(
                s, platformAvailable && capabilities['accounts'] == true);
          } else if (loading) {
            content = const Center(child: CircularProgressIndicator());
          } else if (message != null) {
            content = ListView(
              padding: const EdgeInsets.all(22),
              children: [
                Text(current.label,
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 16),
                Text(message),
                if (message != s.adminModuleRestricted)
                  Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: () => setState(
                            () => _capabilities = _api.read('capabilities')),
                        child: Text(s.hhRefresh),
                      )),
                if (_section == _Section.prices && platformAvailable)
                  Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: OutlinedButton(
                          onPressed: () => ScrapPriceBoardSheet.show(context,
                              apiService: HouseholdApiService(dio: _api.dio)),
                          child: Text(s.hhPrices))),
              ],
            );
          } else if (current.page case final WidgetBuilder page) {
            content = Navigator(
              key: ValueKey(_section),
              onGenerateRoute: (_) => MaterialPageRoute<void>(builder: page),
            );
          } else {
            content = _section == _Section.intelligence
                ? CollectionIntelligence(
                    canViewClusters: capabilities['clusters'] == true,
                    dio: _api.dio,
                    embedded: true)
                : _sectionContent(s, current.label, capabilities);
          }

          final panel = Theme(
              data: Theme.of(context).copyWith(
                colorScheme: ColorScheme.fromSeed(
                    seedColor: const Color(0xff287a52), surface: Colors.white),
                scaffoldBackgroundColor: _paper,
                cardTheme: CardThemeData(
                    color: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: Color(0xffdbe4d9)))),
              ),
              child: Column(children: [
                if (!loading && snapshot.hasData && !platformAvailable)
                  MaterialBanner(
                    leading: const Icon(Icons.cloud_off_outlined),
                    content: Text(s.adminPlatformUnavailable),
                    actions: [
                      TextButton(
                        onPressed: () => setState(
                            () => _capabilities = _api.read('capabilities')),
                        child: Text(s.hhRefresh),
                      ),
                    ],
                  ),
                Expanded(child: content),
              ]));
          return Scaffold(
            backgroundColor: _paper,
            appBar: AppBar(
              leading: compact
                  ? null
                  : IconButton(
                      tooltip: s.commandSidebar,
                      onPressed: () => setState(
                          () => _sidebarCollapsed = !_sidebarCollapsed),
                      icon: Icon(
                          _sidebarCollapsed ? Icons.menu_open : Icons.menu),
                    ),
              title: Text(current.label,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600)),
              centerTitle: false,
              backgroundColor: _forest,
              foregroundColor: Colors.white,
            ),
            drawer: compact
                ? Drawer(
                    backgroundColor: _forest,
                    child: SafeArea(child: navigation(drawer: true)))
                : null,
            body: SafeArea(
              child: compact
                  ? panel
                  : Row(children: [
                      SizedBox(
                        width: _sidebarCollapsed ? 60 : 238,
                        child: Material(
                          color: _forest,
                          child: navigation(drawer: false),
                        ),
                      ),
                      Expanded(child: panel),
                    ]),
            ),
          );
        });
      },
    );
  }

  Widget _account(AppLocalizations s, bool canViewActivity) {
    if (_showActivity && canViewActivity) {
      return Column(children: [
        Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(Icons.arrow_back),
              label: Text(s.adminAccount),
              onPressed: () => setState(() => _showActivity = false),
            )),
        Expanded(
            child: PlatformSettings(
                api: _api,
                section: AdminPlatformSection.audit,
                embedded: true)),
      ]);
    }
    final user = widget.session.user;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(s.adminAccount, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 20),
        Text(user?['full_name']?.toString() ?? ''),
        Text(user?['mobile']?.toString() ?? ''),
        const SizedBox(height: 14),
        if (canViewActivity)
          ListTile(
            leading: const Icon(Icons.history),
            title: Text(s.adminActivityLogs),
            onTap: () => setState(() => _showActivity = true),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton(
            onPressed: _signingOut ? null : _signOut,
            child: Text(s.adminSignOut),
          ),
        ),
      ],
    );
  }

  Widget _sectionContent(AppLocalizations s, String label,
          Map<String, dynamic> capabilities) =>
      ListView(
        key: PageStorageKey(_section),
        padding: const EdgeInsets.all(22),
        children: [
          Wrap(
            spacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(label,
                  style: Theme.of(context)
                      .textTheme
                      .headlineMedium
                      ?.copyWith(color: _forest)),
              IconButton(
                  tooltip: s.hhRefresh,
                  onPressed: () => _reload(),
                  icon: const Icon(Icons.refresh)),
              if (_section == _Section.traders ||
                  _section == _Section.collectors)
                FilledButton.icon(
                  onPressed: () => _invite(_section == _Section.traders),
                  icon: const Icon(Icons.person_add_alt_outlined),
                  label: Text(s.adminInvite),
                ),
            ],
          ),
          const SizedBox(height: 18),
          if (_section == _Section.pickups)
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                FutureBuilder(
                  future: _pickupLocalities,
                  builder: (context, snapshot) {
                    final localities =
                        snapshot.data?['localities'] as List? ?? [];
                    return DropdownButton<String>(
                      value: _pickupLocality ?? '',
                      items: [
                        DropdownMenuItem(value: '', child: Text(s.hhLocality)),
                        for (final locality in localities)
                          DropdownMenuItem(
                            value: locality['locality_id'] as String,
                            child: Text(locality['locality_name'] as String),
                          ),
                      ],
                      onChanged: (value) {
                        _pickupLocality = value == '' ? null : value;
                        _reload(0);
                      },
                    );
                  },
                ),
                DropdownButton<String>(
                  value: _pickupAssignment ?? '',
                  items: [
                    DropdownMenuItem(value: '', child: Text(s.adminAll)),
                    DropdownMenuItem(
                        value: 'assigned', child: Text(s.hhAssigned)),
                    DropdownMenuItem(
                        value: 'unassigned',
                        child: Text(s.adminPendingPickups)),
                  ],
                  onChanged: (value) {
                    _pickupAssignment = value == '' ? null : value;
                    _reload(0);
                  },
                ),
                DropdownButton<String>(
                  value: _status ?? '',
                  items: [
                    DropdownMenuItem(value: '', child: Text(s.adminAll)),
                    DropdownMenuItem(
                        value: 'pending', child: Text(s.hhPending)),
                    DropdownMenuItem(
                        value: 'completed', child: Text(s.hhCompleted)),
                    DropdownMenuItem(
                        value: 'cancelled', child: Text(s.hhCancelled)),
                  ],
                  onChanged: (value) {
                    _status = value == '' ? null : value;
                    _reload(0);
                  },
                ),
              ],
            ),
          if (const [_Section.users, _Section.traders, _Section.collectors]
              .contains(_section)) ...[
            Wrap(
                spacing: 12,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                      width: 250,
                      child: TextField(
                        controller: _search,
                        onSubmitted: (_) => _reload(0),
                        decoration: InputDecoration(
                          labelText: s.adminSearch,
                          suffixIcon: IconButton(
                              tooltip: s.adminSearch,
                              onPressed: () => _reload(0),
                              icon: const Icon(Icons.search)),
                        ),
                      )),
                  if (_section == _Section.users)
                    DropdownButton<String>(
                      value: _role ?? '',
                      items: [
                        DropdownMenuItem(value: '', child: Text(s.adminAll)),
                        for (final role in [
                          'household',
                          'trader',
                          'collector',
                          'admin'
                        ])
                          DropdownMenuItem(
                              value: role, child: Text(_roleLabel(s, role))),
                      ],
                      onChanged: (role) {
                        _role = role == '' ? null : role;
                        _reload(0);
                      },
                    ),
                  DropdownButton<String>(
                    value: _status ?? '',
                    items: [
                      DropdownMenuItem(value: '', child: Text(s.adminAll)),
                      for (final status in [
                        'active',
                        'pending_approval',
                        'pending_phone',
                        'rejected',
                        'suspended'
                      ])
                        DropdownMenuItem(
                            value: status,
                            child: Text(_statusLabel(s, status))),
                    ],
                    onChanged: (status) {
                      _status = status == '' ? null : status;
                      _reload(0);
                    },
                  ),
                  if (_trader != null)
                    InputChip(
                        label: Text('${s.adminTeam} · $_trader'),
                        onDeleted: () {
                          _trader = null;
                          _pickupLocality = null;
                          _pickupAssignment = null;
                          _reload(0);
                        }),
                ]),
            const SizedBox(height: 16),
          ],
          FutureBuilder(
            key: ValueKey(_section),
            future: _data ??= _load(),
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              final data = snapshot.data;
              if (data == null) return _failure(s, () => _reload());
              if (_section == _Section.overview) {
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _overview(s, data),
                      if (capabilities['prices'] is bool)
                        OverviewSignals(
                          api: _api,
                          hasDemand: capabilities['pickups'] == true,
                          hasReports: capabilities['reports'] == true,
                          onDemand: () => _select(_Section.intelligence),
                          onPredictive: () => _select(_Section.predictive),
                          onMarket: () => _select(_Section.marketIntelligence),
                        ),
                    ]);
              }
              final items =
                  (data['items'] as List<dynamic>).cast<Map<String, dynamic>>();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (items.isEmpty) Text(s.adminEmpty),
                  for (final row in items)
                    ListTile(
                      tileColor: Colors.white,
                      onTap: () => _openDetails(row),
                      title: Text(_title(row)),
                      subtitle: Text([
                        if (row['role'] case final String role)
                          _roleLabel(s, role),
                        if (row['mobile'] case final String mobile) mobile,
                        if (row['locality_id'] case final String locality)
                          locality,
                        if (row['status'] case final String status)
                          _statusLabel(s, status),
                      ].join(' · ')),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  if (_offset > 0 || data['has_more'] == true)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(
                          tooltip: s.adminPrevious,
                          onPressed: _offset == 0
                              ? null
                              : () => _reload(_offset - _pageSize),
                          icon: const Icon(Icons.arrow_back),
                        ),
                        Text('${_offset + 1}–${_offset + items.length}'),
                        IconButton(
                          tooltip: s.adminNext,
                          onPressed: data['has_more'] != true
                              ? null
                              : () => _reload(_offset + _pageSize),
                          icon: const Icon(Icons.arrow_forward),
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
        ],
      );

  Widget _overview(AppLocalizations s, Map<String, dynamic> data) {
    final labels = {
      'households': s.adminHouseholds,
      'traders': s.adminActiveTraders,
      'collectors': s.adminActiveCollectors,
      'applications': s.adminApplications,
      'pickups': s.adminPendingPickups,
      'transactions': s.adminPendingTransactions,
      'assigned_pickups': s.hhAssigned,
      'confirmed': s.hhCompleted,
      'disputed': s.hhDisputed,
    };
    return LayoutBuilder(builder: (context, bounds) {
      final width = bounds.maxWidth;
      final columns = width >= 960
          ? 4
          : width >= 560
              ? 3
              : width >= 310
                  ? 2
                  : 1;
      final cardWidth = (width - 12 * (columns - 1)) / columns;
      final activity = data["recent_activity"] as List? ?? [];
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 12, runSpacing: 12, children: [
          for (final entry in labels.entries)
            if (data[entry.key] case final num count)
              Container(
                width: cardWidth,
                constraints: const BoxConstraints(minHeight: 96),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: const Color(0xffdbe4d9)),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(count.toString(),
                        style: const TextStyle(
                          color: _forest,
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                        )),
                    Text(entry.value),
                  ],
                ),
              ),
        ]),
        if (activity.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(s.platformAudit, style: Theme.of(context).textTheme.titleLarge),
          for (final entry in activity)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(entry['action'].toString().replaceAll('_', ' ')),
              subtitle: Text(entry['created_at'].toString()),
            ),
        ],
      ]);
    });
  }

  Widget _failure(AppLocalizations s, VoidCallback retry) => Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(s.adminFailure),
            TextButton(onPressed: retry, child: Text(s.hhRefresh)),
          ],
        ),
      );
}
