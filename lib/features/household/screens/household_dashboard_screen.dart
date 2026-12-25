import '../household_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../onboarding/providers/locale_provider.dart';
import 'package:latlong2/latlong.dart';
import 'package:go_router/go_router.dart';
import '../models/locality_model.dart';
import '../models/pickup_booking_model.dart';
import '../models/scrap_price_model.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../auth/services/session_controller.dart';
import '../services/household_api_service.dart';
import 'booking/book_pickup_sheet.dart';
import 'guide/safe_recovery_guide_sheet.dart';
import 'prices/scrap_price_board_sheet.dart';
import 'household_section.dart';
import 'tabs/community_collection_tab.dart';
import 'tabs/ewaste_tab.dart';
import 'tabs/home_tab.dart';
import 'tabs/my_pickups_tab.dart';
import 'tabs/profile_tab.dart';
import 'rewards_wallet_view.dart';
import '../../../l10n/app_localizations.dart';

class HouseholdDashboardScreen extends ConsumerStatefulWidget {
  const HouseholdDashboardScreen({
    super.key,
    this.sessionController,
    this.apiService,
    this.section = HouseholdSection.home,
  });

  /// Optional injection keeps widget tests isolated from platform secure storage.
  final SessionController? sessionController;
  final HouseholdApiService? apiService;
  final HouseholdSection section;

  @override
  ConsumerState<HouseholdDashboardScreen> createState() =>
      _HouseholdDashboardScreenState();
}

class _HouseholdDashboardScreenState
    extends ConsumerState<HouseholdDashboardScreen> {
  late final SessionController _session;
  late final HouseholdApiService _apiService;
  void _open(HouseholdSection section) {
    if (section != widget.section) context.go(section.path);
  }

  bool _signingOut = false;
  static const _languages = {
    'en': 'English',
    'kn': 'ಕನ್ನಡ',
    'hi': 'हिन्दी',
    'te': 'తెలుగు',
    'ur': 'اردو',
  };
  late Future<List<PickupBookingResponse>> _pickups;
  Future<List<ScrapPriceItem>>? _homePrices;
  Future<Map<String, double>>? _homePriceChanges;

  Future<List<ScrapPriceItem>> _loadHomePrices() async {
    final locality =
        (_session.user?['locality_id'] as String?)?.replaceAll('_', ' ');
    const general = 'ballari general';
    final rates = (await _apiService.fetchPriceBoard())
        .where((row) =>
            row.marketStage == 'household_buying' &&
            (row.qualityGrade == 'standard' || row.qualityGrade.isEmpty) &&
            (row.locality == locality || row.locality == general))
        .toList()
      ..sort((a, b) => b.lastUpdated.compareTo(a.lastUpdated));
    final selected = <String, ScrapPriceItem>{};
    for (final rate in rates) {
      if (rate.locality == locality &&
          selected[rate.materialId]?.locality != locality) {
        selected[rate.materialId] = rate;
      } else {
        selected.putIfAbsent(rate.materialId, () => rate);
      }
    }
    return selected.values.toList();
  }

  Future<Map<String, double>> _loadPriceChanges(
      Future<List<ScrapPriceItem>> prices) async {
    final published =
        await prices.catchError((Object _) => const <ScrapPriceItem>[]);
    final changes = await Future.wait(
      HomeTab.previewMaterialIds.map((id) async {
        final current =
            published.where((row) => row.materialId == id).firstOrNull;
        if (current == null) return null;
        try {
          final previous = await _apiService.fetchPreviousPrice(current);
          if (previous == null) return null;
          return MapEntry(id, current.indicativeRatePerKg - previous);
        } catch (_) {
          return null;
        }
      }),
    );
    return Map.fromEntries(changes.nonNulls);
  }

  late Future<List<Map<String, dynamic>>> _transactions;
  late final Future<List<LocalityModel>> _localities =
      _apiService.fetchLocalities();
  final _homeScroll = ScrollController();
  String? _locality;
  LatLng? _point, _focus;

  void _loadActivity() {
    _pickups = _apiService.fetchPersonalPickups();
    _transactions = _apiService.fetchTransactions();
    _homePrices = null;
    _homePriceChanges = null;
    _pickups.ignore();
    _transactions.ignore();
  }

  void _refresh() => setState(_loadActivity);

  void _openPickup(PickupBookingResponse pickup) {
    final locality = LocalityModel.verifiedBallariLocalities
        .where((item) => item.localityId == pickup.localityId)
        .firstOrNull;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(pickupStatus(context, pickup)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(pickup.requestId),
              const SizedBox(height: 12),
              Text(locality?.localityName ?? pickup.localityId),
              Text(MaterialLocalizations.of(context)
                  .formatMediumDate(pickup.preferredDate)),
              Text(pickupTimeSlot(context, pickup.preferredTimeSlot)),
              Text(pickup.materials
                  .map((value) => value.replaceAll('_', ' '))
                  .join(', ')),
              if (pickup.bookingType == 'society')
                Text(householdStrings(context).societyBooking),
              if (pickup.acceptedFeePaise case final int fee)
                Text('${householdStrings(context).convenienceFee} ₹${(fee / 100).toStringAsFixed(2)}'),
              if (pickup.notes case final notes?) Text(notes),
            ],
          ),
        ),
        actions: [
          if (pickup.hasCoordinates)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                setState(() {
                  _focus = LatLng(pickup.latitude, pickup.longitude);
                });
                _open(HouseholdSection.collection);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_homeScroll.hasClients) _homeScroll.jumpTo(0);
                });
              },
              child: Text(householdStrings(context).hhShowMap),
            ),
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).closeButtonLabel)),
        ],
      ),
    );
  }

  Widget _activity({bool preview = false, VoidCallback? onRequestPickup}) =>
      MyPickupsTab(
        pickups: _pickups,
        transactions: _transactions,
        onRequestPickup:
            onRequestPickup ?? () => _open(HouseholdSection.collection),
        onOpen: _openPickup,
        onRefresh: _refresh,
        preview: preview,
        apiService: _apiService,
      );

  @override
  void initState() {
    super.initState();
    _session = widget.sessionController ?? SessionController.instance;
    _apiService = widget.apiService ?? HouseholdApiService();
    _locality = _session.user?['locality_id'] as String?;
    _loadActivity();
  }

  @override
  void dispose() {
    _homeScroll.dispose();
    super.dispose();
  }

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      await _session.signOut();
    } catch (_) {
      // Local credentials cleared even if remote server revocation fails.
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  Future<void> _openBookingSheet() async {
    await BookPickupSheet.show(
      context,
      apiService: _apiService,
      sessionController: _session,
      initialPoint: _point,
      initialLocality: _locality,
    );
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final user = _session.user;
    final strings = householdStrings(context);
    final s = AppLocalizations.of(context);
    final name = (user?['full_name'] as String?)?.trim() ?? '';
    final firstName = name.split(' ').first;

    final destinations = {
      HouseholdSection.home: (strings.hhHome, Icons.home_outlined),
      HouseholdSection.collection: (
        strings.hhCollection,
        Icons.local_shipping_outlined
      ),
      HouseholdSection.activity: (
        strings.hhActivity,
        Icons.receipt_long_outlined
      ),
      HouseholdSection.rewards: (
        s.householdRewards,
        Icons.card_giftcard_outlined
      ),
      HouseholdSection.ewaste: (strings.hhEWaste, Icons.devices_outlined),
      HouseholdSection.prices: (strings.hhPrices, Icons.currency_rupee),
      HouseholdSection.guide: (strings.hhGuide, Icons.menu_book_outlined),
      HouseholdSection.profile: (strings.hhProfile, Icons.person_outline),
    };
    final compact = MediaQuery.sizeOf(context).width < 1100;
    const mobileSections = [
      HouseholdSection.home,
      HouseholdSection.collection,
      HouseholdSection.activity,
      HouseholdSection.rewards,
    ];
    final selected = widget.section;
    const forest = Color(0xff173d2f);
    final localityName = LocalityModel.verifiedBallariLocalities
        .where((item) => item.localityId == user?['locality_id'])
        .firstOrNull
        ?.localityName;

    final content = switch (selected) {
      HouseholdSection.home => HomeTab(
          firstName: firstName,
          onCollection: () => _open(HouseholdSection.collection),
          onEWaste: () => _open(HouseholdSection.ewaste),
          onPrices: () => _open(HouseholdSection.prices),
          onGuide: () => _open(HouseholdSection.guide),
          onActivity: () => _open(HouseholdSection.activity),
          pickups: _pickups,
          transactions: _transactions,
          prices: _homePrices ??= _loadHomePrices(),
          priceChanges: _homePriceChanges ??= _loadPriceChanges(_homePrices!),
          onOpenPickup: _openPickup,
        ),
      HouseholdSection.collection => FutureBuilder(
          future: _localities,
          builder: (context, localities) => FutureBuilder(
            future: _pickups,
            builder: (context, pickups) => CommunityCollectionTab(
              scrollController: _homeScroll,
              localities: localities.data ?? const [],
              locality: _locality,
              point: _point,
              focus: _focus,
              onLocality: (item) => setState(() {
                _locality = item.localityId;
                _focus = LatLng(item.latitude, item.longitude);
              }),
              onPoint: (point) => setState(() => _point = point),
              pickups: pickups.data ?? const [],
              onOpenPickup: _openPickup,
              onRequestPickup: _openBookingSheet,
              onViewPickups: () => _open(HouseholdSection.activity),
              activity:
                  _activity(preview: true, onRequestPickup: _openBookingSheet),
            ),
          ),
        ),
      HouseholdSection.activity => SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: _activity(),
        ),
      HouseholdSection.rewards =>
        RewardsWalletView(apiService: _apiService),
      HouseholdSection.ewaste =>
        EWasteTab(
          onOpenGuide: () => _open(HouseholdSection.guide),
          householdId: (user?['user_id'] as String?) ?? '',
          apiService: _apiService,
        ),
      HouseholdSection.prices => ScrapPriceBoardSheet(apiService: _apiService),
      HouseholdSection.guide => const SafeRecoveryGuideSheet(),
      HouseholdSection.profile =>
        ProfileTab(user: user, onSignOut: _signOut, signingOut: _signingOut),
    };

    final theme = Theme.of(context);
    final householdTheme = theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        primary: const Color(0xff287a52),
        surface: const Color(0xfffffff9),
        outlineVariant: const Color(0xffdae4d7),
      ),
      cardTheme: theme.cardTheme.copyWith(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xffdce4d9)),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: const Color(0xfff7f5ed),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: false,
        backgroundColor: const Color(0xfffffdf7),
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.recycling_rounded, color: forest),
            SizedBox(width: 8),
            Flexible(
              child: Text('ScrapWise',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleLarge),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            initialValue: Localizations.localeOf(context).languageCode,
            tooltip: strings.hhLanguage,
            icon: const Icon(Icons.translate_outlined),
            onSelected: (code) =>
                ref.read(localeProvider.notifier).setLocale(Locale(code)),
            itemBuilder: (_) => [
              for (final entry in _languages.entries)
                PopupMenuItem(value: entry.key, child: Text(entry.value)),
            ],
          ),
          IconButton(
            tooltip: strings.hhProfile,
            onPressed: () => _open(HouseholdSection.profile),
            icon: const Icon(Icons.account_circle_outlined),
          ),
          if (compact)
            Builder(
                builder: (context) => IconButton(
                      tooltip: strings.hhHomeMore,
                      onPressed: () => Scaffold.of(context).openEndDrawer(),
                      icon: const Icon(Icons.menu),
                    )),
          const SizedBox(width: 8),
        ],
      ),
      endDrawer: compact
          ? Drawer(
              child: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    for (final entry in destinations.entries)
                      ListTile(
                        selected: selected == entry.key,
                        leading: Icon(entry.value.$2),
                        title: Text(entry.value.$1),
                        onTap: () {
                          Navigator.of(context).pop();
                          _open(entry.key);
                        },
                      ),
                  ],
                ),
              ),
            )
          : null,
      body: SafeArea(
        child: Row(
          children: [
            if (!compact)
              SizedBox(
                width: 222,
                child: Material(
                  color: const Color(0xffedf2e9),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(10, 24, 10, 12),
                    children: [
                      for (final entry in destinations.entries)
                        ListTile(
                          minTileHeight: 48,
                          horizontalTitleGap: 10,
                          hoverColor: const Color(0xffe1ebdd),
                          selected: selected == entry.key,
                          selectedColor: forest,
                          selectedTileColor: const Color(0xffdde6d7),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                          leading: Icon(entry.value.$2, size: 20),
                          title: Text(entry.value.$1,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(
                                    color: forest,
                                    fontWeight: selected == entry.key
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  )),
                          onTap: () => _open(entry.key),
                        ),
                      const SizedBox(height: 24),
                      Card(
                        margin: EdgeInsets.zero,
                        elevation: 0,
                        color: const Color(0xffdce9dc),
                        child: ListTile(
                          leading: const Icon(Icons.account_circle_outlined),
                          title: Text(name.isEmpty ? strings.hhProfile : name),
                          subtitle:
                              localityName == null ? null : Text(localityName),
                          onTap: () => _open(HouseholdSection.profile),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxWidth: switch (selected) {
                    HouseholdSection.home ||
                    HouseholdSection.collection =>
                      1320,
                    _ => 760,
                  }),
                  child: Theme(
                    data: householdTheme,
                    child: AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 140),
                      child: SizedBox.expand(
                          key: ValueKey(selected), child: content),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: compact
          ? BottomAppBar(
              color: const Color(0xfffffdf7),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              height: 68,
              child: Row(
                children: [
                  for (final section in mobileSections)
                    Expanded(
                      child: Semantics(
                        selected: selected == section,
                        child: TextButton(
                          style: TextButton.styleFrom(foregroundColor: forest),
                          onPressed: () => _open(section),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(destinations[section]!.$2, size: 20),
                              const SizedBox(height: 3),
                              Flexible(
                                  child: Text(
                                destinations[section]!.$1,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: selected == section
                                        ? FontWeight.w800
                                        : FontWeight.w500),
                              )),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            )
          : null,
    );
  }
}
