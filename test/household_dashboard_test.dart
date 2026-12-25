import 'package:scrapwise/features/household/models/scrap_price_model.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scrapwise/core/theme/app_theme.dart';
import 'package:scrapwise/app/router.dart';
import 'package:scrapwise/features/household/screens/household_section.dart';
import 'package:scrapwise/features/household/screens/rewards_wallet_view.dart';
import 'package:scrapwise/features/auth/services/auth_service.dart';
import 'package:scrapwise/features/auth/services/session_controller.dart';
import 'package:scrapwise/features/household/models/locality_model.dart';
import 'package:scrapwise/features/household/models/pickup_booking_model.dart';
import 'package:scrapwise/features/household/screens/household_dashboard_screen.dart';
import 'package:scrapwise/features/household/services/household_api_service.dart';
import 'package:scrapwise/l10n/app_localizations.dart';

class _TestAuthService extends AuthService {
  _TestAuthService({this.role = 'household'});
  final String role;
  @override
  Future<Map<String, dynamic>?> restoreSession() async => {
        'user_id': 'demo-household-1',
        'full_name': 'Demo Household',
        'mobile': '+919876543210',
        'role': role,
        'status': 'active',
        'phone_verified': true,
      };

  @override
  Future<void> logout() async {}
}

class _TestHouseholdApiService extends HouseholdApiService {
  List<PickupBookingResponse> pickups = [];
  List<Map<String, dynamic>> transactions = [];
  List<ScrapPriceItem> prices = [];
  bool failTransactions = false;
  bool failPrices = false;
  int rewardWalletRequests = 0;
  int rewardWalletFailures = 0;
  @override
  Future<List<LocalityModel>> fetchLocalities() async =>
      LocalityModel.verifiedBallariLocalities;

  @override
  Future<List<PickupBookingResponse>> fetchPersonalPickups() async => pickups;

  @override
  Future<List<Map<String, dynamic>>> fetchTransactions() async {
    if (failTransactions) throw StateError('Transactions unavailable');
    return transactions;
  }

  @override
  Future<List<ScrapPriceItem>> fetchPriceBoard() async {
    if (failPrices) throw StateError('Prices unavailable');
    return prices;
  }

  @override
  Future<double?> fetchPreviousPrice(ScrapPriceItem current) async => 8;

  @override
  Future<Map<String, dynamic>> fetchRewardsWallet() async {
    rewardWalletRequests++;
    if (rewardWalletFailures > 0) {
      rewardWalletFailures--;
      throw StateError('Rewards wallet unavailable');
    }
    return {
      'wallet': {
        'balance': 0.0,
        'total_earned': 0.0,
        'total_redeemed': 0.0,
      },
      'ledger': <Map<String, dynamic>>[],
      'coupons': <Map<String, dynamic>>[],
      'expired_coupons': <Map<String, dynamic>>[],
      'redeemed_coupons': <Map<String, dynamic>>[],
      'redemptions': <Map<String, dynamic>>[],
    };
  }
}

void main() {
  late SessionController session;
  late _TestHouseholdApiService apiService;

  setUp(() async {
    session = SessionController(authService: _TestAuthService());
    apiService = _TestHouseholdApiService();
    await session.restoreSession();
  });

  tearDown(() => session.dispose());

  Widget app({
    Locale? locale,
    HouseholdSection section = HouseholdSection.home,
  }) {
    final router = createAppRouter(
      initialLocation: section.path,
      sessionController: session,
      householdApiService: apiService,
    );
    addTearDown(router.dispose);
    return ProviderScope(
      child: MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.light,
        locale: locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
  }

  testWidgets('household home renders four shortcuts and opens booking form',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(app());

    // 1. Personalized Greeting
    expect(find.text('Hello, Demo'), findsOneWidget);
    expect(find.byType(FlutterMap), findsNothing);

    // 2. Four Prominent Feature Shortcuts
    expect(find.text('Community Collection'), findsWidgets);
    expect(find.text('E-Waste Intelligence'), findsOneWidget);
    expect(find.text('Local Price Board'), findsWidgets);
    expect(find.text('Safe Recovery Guide'), findsOneWidget);

    // 3. Primary Booking Action
    final schedule = find.widgetWithText(FilledButton, 'Schedule a pickup');
    expect(schedule, findsOneWidget);
    await tester.tap(schedule);
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsOneWidget);
    await tester.tap(schedule);
    await tester.pumpAndSettle();

    // 4. Verify booking form opens with material choices and strictly no weight entry
    expect(find.text('Request a scrap pickup'), findsOneWidget);
    expect(find.text('Choose your pickup location'), findsOneWidget);
    expect(find.textContaining('No weight entry needed'), findsWidgets);
    expect(find.text('Estimated scrap weight'), findsNothing);
    expect(find.text('Actual scrap weight'), findsNothing);
  });

  testWidgets('Rewards displays valid empty wallet and coupon states',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(app(section: HouseholdSection.rewards));
    await tester.pumpAndSettle();

    expect(apiService.rewardWalletRequests, 1);
    expect(find.byType(RewardsWalletView), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(RewardsWalletView),
        matching: find.text('Household Rewards'),
      ),
      findsOneWidget,
    );
    expect(find.text('Available coupons'), findsOneWidget);
    expect(find.text('No coupons available.'), findsOneWidget);
    expect(find.text('Reward history'), findsOneWidget);
    expect(find.text('No reward activity yet.'), findsOneWidget);
    expect(find.text('No coupon redemptions.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Rewards shows request errors and retry reloads the wallet',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    apiService.rewardWalletFailures = 1;

    await tester.pumpWidget(app(section: HouseholdSection.rewards));
    await tester.pumpAndSettle();

    expect(find.text('Could not load rewards.'), findsOneWidget);
    expect(apiService.rewardWalletRequests, 1);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(apiService.rewardWalletRequests, 2);
    expect(find.text('No coupons available.'), findsOneWidget);
    expect(find.text('Could not load rewards.'), findsNothing);
  });

  testWidgets(
      'Home previews household prices and My Activity shows confirmed totals',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    apiService.pickups = [
      PickupBookingResponse.fromJson({
        'status': 'pending',
        'created_at': '2026-11-26T09:00:00Z',
      }),
    ];
    apiService.transactions = [
      {
        'transaction_status': 'confirmed',
        'confirmed_at': '2026-11-27T09:00:00Z',
        'total_amount': 45,
        'convenience_fee': 0.50,
        'household_payout': 44.50,
        'materials': [
          {'actual_weight_kg': 5.25}
        ],
      },
      {
        'transaction_status': 'disputed',
        'disputed_at': '2026-11-27T10:00:00Z',
        'total_amount': 1000,
        'materials': [
          {'actual_weight_kg': 80}
        ],
      },
    ];
    apiService.prices = [
      for (final (stage, rate) in [
        ('household_buying', 10.0),
        ('trader_selling', 99.0)
      ])
        ScrapPriceItem(
          materialId: 'newspaper',
          materialName: 'Newspaper',
          indicativeRatePerKg: rate,
          locality: 'ballari general',
          priceSource: 'Test fixture',
          lastUpdated: DateTime.utc(2026, 11, 27),
          marketStage: stage,
          effectiveDate: '2026-11-27',
        ),
    ];
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.textContaining('₹45.00'), findsNothing);
    expect(find.text('₹10.00/kg'), findsOneWidget);
    expect(find.text('+₹2.00'), findsOneWidget);
    expect(find.textContaining('99.00'), findsNothing);
    expect(find.text('Transaction confirmed'), findsOneWidget);
    expect(find.text('Pickup requested'), findsOneWidget);
    for (final unwanted in [
      'Your recycling impact',
      'Pending pickups',
      'Confirmed collections',
      'Confirmed value',
      'Price board updated',
    ]) {
      expect(find.text(unwanted), findsNothing);
    }
    final home = find.byKey(const ValueKey('household-home-scroll'));
    final viewActivity = find.text('View all activity');
    expect(find.descendant(of: home, matching: find.text('View all prices')),
        findsOneWidget);
    expect(find.descendant(of: home, matching: find.text('My Activity')),
        findsNothing);
    await tester.ensureVisible(viewActivity);
    await tester.tap(viewActivity);
    await tester.pumpAndSettle();
    expect(find.text('Recovered weight: 5.25 kg'), findsOneWidget);
    expect(find.text('Confirmed collections: 1'), findsOneWidget);
    expect(find.text('Confirmed value: ₹44.50'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(1920, 1080),
    const Size(1440, 900),
    const Size(1366, 768),
    const Size(820, 1024),
    const Size(320, 640),
  ]) {
    testWidgets('Household Home fits a ${size.width}px viewport',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(app(locale: const Locale('ur')));
      await tester.pumpAndSettle();
      final home = find.byKey(const ValueKey('household-home-scroll'));
      expect(home, findsOneWidget);
      final scrollable = find.descendant(
        of: home,
        matching: find.byType(Scrollable),
      );
      final strings = AppLocalizations.of(tester.element(home));
      await tester.scrollUntilVisible(find.text(strings.hhHomeAllActivity), 450,
          scrollable: scrollable);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  for (final locale in ['en', 'kn', 'hi', 'te', 'ur']) {
    testWidgets('Compact Home handles $locale and unavailable totals',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      apiService.failTransactions = true;
      apiService.failPrices = true;
      await tester.pumpWidget(app(locale: Locale(locale)));
      await tester.pumpAndSettle();
      final strings = AppLocalizations.of(tester.element(find.byType(AppBar)));
      final more = find.byTooltip(strings.hhHomeMore);
      expect(more, findsOneWidget);
      await tester.tap(more);
      await tester.pumpAndSettle();
      final drawer = find.byType(Drawer);
      expect(drawer, findsOneWidget);
      expect(Directionality.of(tester.element(drawer)),
          locale == 'ur' ? TextDirection.rtl : TextDirection.ltr);
      await tester.tap(
          find.descendant(of: drawer, matching: find.text(strings.hhPrices)));
      await tester.pumpAndSettle();
      expect(drawer, findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('compact Urdu layout keeps the map and booking action usable',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
        app(locale: const Locale('ur'), section: HouseholdSection.collection));
    await tester.pumpAndSettle();

    final map = find.byType(FlutterMap);
    expect(map, findsOneWidget);
    expect(Directionality.of(tester.element(map)), TextDirection.rtl);
    expect(tester.getSize(map).width, greaterThan(340));
    final action = find.widgetWithIcon(FilledButton, Icons.add);
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('household navigation tabs and profile display truthful state',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(app());

    // Tab 1: My Pickups
    await tester.tap(find.descendant(
        of: find.byType(BottomAppBar), matching: find.text('My Activity')));
    await tester.pumpAndSettle();
    expect(find.text('No pickups scheduled yet'), findsOneWidget);

    // Tab 2: E-Waste
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('E-Waste Intelligence'));
    await tester.pumpAndSettle();
    expect(find.text('E-Waste Intelligence'), findsOneWidget);
    expect(find.textContaining('AI-Assisted Device Assessment'), findsOneWidget);

    // Tab 3: Profile
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Demo Household'), findsOneWidget);
    expect(find.text('+919876543210'), findsOneWidget);
    expect(find.text('Sign Out'), findsOneWidget);

    // Sign out test
    await tester.tap(find.text('Sign Out'));
    await tester.pump();
    expect(session.status, SessionStatus.unauthenticated);
  });

  testWidgets(
      'price board and safe recovery guide open with truthful disclaimers',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(app());

    // Open Price Board
    await tester.tap(find.text('View all prices').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Indicative reference rates'), findsOneWidget);
    expect(find.text('No verified reference rates are available.'),
        findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    // Open Safe Recovery Guide
    await tester.tap(find.text('Safe Recovery Guide'));
    await tester.pumpAndSettle();
    expect(find.text('Scrap Segregation at Source'), findsOneWidget);
    expect(find.text('Safe Handling of Electronic Waste'), findsOneWidget);
    expect(find.text('Responsible Recycling'), findsOneWidget);
  });

  testWidgets(
      'cold feature URL restores the household session and opens the map',
      (tester) async {
    final restored = SessionController(authService: _TestAuthService());
    addTearDown(restored.dispose);
    final router = createAppRouter(
      initialLocation: HouseholdSection.collection.path,
      sessionController: restored,
      householdApiService: apiService,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
        child: MaterialApp.router(
      routerConfig: router,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    )));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(restored.isAuthenticated, isTrue);
    expect(router.routeInformationProvider.value.uri.path,
        HouseholdSection.collection.path);
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.byType(HouseholdDashboardScreen), findsOneWidget);
  });

  testWidgets('collector session cannot open a household feature URL',
      (tester) async {
    final collector =
        SessionController(authService: _TestAuthService(role: 'collector'));
    addTearDown(collector.dispose);
    await collector.restoreSession();
    final router = createAppRouter(
      initialLocation: HouseholdSection.collection.path,
      sessionController: collector,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
        child: MaterialApp.router(
      routerConfig: router,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    )));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path,
        collector.dashboardPath);
    expect(find.byType(HouseholdDashboardScreen), findsNothing);
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('Home loads in ${locale.languageCode}', (tester) async {
      await tester.pumpWidget(app(locale: locale));
      await tester.pumpAndSettle();
      final element = tester.element(find.byType(HouseholdDashboardScreen));
      final strings = AppLocalizations.of(element);
      expect(find.text(strings.hhHeroTitle), findsOneWidget);
      expect(find.byType(FlutterMap), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
