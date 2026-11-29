import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scrapwise/app/router.dart';
import 'package:scrapwise/core/constants/app_constants.dart';
import 'package:scrapwise/core/widgets/sw_button.dart';
import 'package:scrapwise/features/admin/admin_api.dart';
import 'package:scrapwise/features/admin/admin_dashboard.dart';
import 'package:scrapwise/features/admin/collection_intelligence.dart';
import 'package:scrapwise/features/maps/collection_map.dart';
import 'package:scrapwise/features/prices/daily_price_editor.dart';
import 'package:scrapwise/features/household/models/scrap_material.dart';
import 'package:scrapwise/features/auth/screens/collector_invitation_screen.dart';
import 'package:scrapwise/features/auth/screens/trader_application_screen.dart';
import 'package:scrapwise/features/auth/services/auth_service.dart';
import 'package:scrapwise/features/auth/services/session_controller.dart';
import 'package:scrapwise/l10n/app_localizations.dart';

class _SessionProfile extends AuthService {
  @override
  Future<Map<String, dynamic>?> restoreSession() async => {
        'user_id': 'admin-test',
        'mobile': '+919777777777',
        'full_name': 'Test Admin',
        'role': 'admin',
        'status': 'active',
        'phone_verified': true,
      };
}

Widget _app(Widget screen, {Locale? locale}) => MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: screen,
    );

void main() {
  testWidgets(
      'admin renders backend overview and opens authorized user records',
      (tester) async {
    tester.view.physicalSize = const Size(1250, 940);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = SessionController(authService: _SessionProfile());
    addTearDown(session.dispose);
    await session.restoreSession();
    final requested = <String>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8000'));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
      requested.add(request.path);
      final response = switch (request.path) {
        '/api/auth/admin/capabilities' => {
            'accounts': true,
            'pickups': false,
            'prices': false,
            'clusters': false,
            'reports': false,
          },
        '/api/auth/admin/overview' => {'households': 19},
        '/api/auth/admin/users' => {
            'items': [
              {
                'user_id': 'user-1',
                'full_name': 'Listed account',
                'mobile': '+919800000000',
                'role': 'household',
                'status': 'active',
                'created_at': '2026-11-26T12:00:00Z',
              },
            ],
            'has_more': false,
          },
        _ => <String, dynamic>{},
      };
      handler.resolve(Response(requestOptions: request, data: response));
    }));
    await tester.pumpWidget(
        _app(AdminDashboard(session: session, api: AdminApi(dio: dio))));
    await tester.pumpAndSettle();
    expect(find.text('19'), findsOneWidget);
    expect(find.text('Pickup Management'), findsWidgets);
    await tester.ensureVisible(find.text('User Management').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('User Management').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Listed account'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Registration date'), findsOneWidget);
    expect(requested, [
      '/api/auth/admin/capabilities',
      '/api/auth/admin/overview',
      '/api/prices/published',
      '/api/auth/admin/users',
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'authenticated Admin route exposes named modules and keeps restricted endpoints idle',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = SessionController(authService: _SessionProfile());
    addTearDown(session.dispose);
    await session.restoreSession();
    final requested = <String>[];
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
        requested.add(request.path);
        final data = switch (request.path) {
          '/api/auth/admin/capabilities' => {
              'accounts': true,
              'pickups': true,
              'prices': false,
              'clusters': false,
              'reports': false,
            },
          '/api/auth/admin/overview' => {'households': 1},
          '/api/platform/materials' => {'materials': []},
          '/api/platform/localities' => {'localities': []},
          '/api/pickups/heatmap' => {'heatmap_points': []},
          '/api/forecast' => {'localities': []},
          '/api/prices/published' => {'prices': []},
          '/api/platform/admin/pickups' ||
          '/api/platform/admin/ewaste/partners' ||
          '/api/platform/admin/audit-logs' =>
            {'items': []},
          _ => throw StateError('Unexpected request ${request.path}'),
        };
        handler.resolve(Response(requestOptions: request, data: data));
      }));
    final router = createAppRouter(
      initialLocation: AppConstants.routeAdminDashboard,
      sessionController: session,
      adminApi: AdminApi(dio: dio),
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
      routerConfig: router,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
    ));
    await tester.pumpAndSettle();
    expect(find.byType(AdminDashboard), findsOneWidget);
    for (final label in [
      'Platform overview',
      'User Management',
      'Trader Management',
      'Collector Management',
      'Pickup Management',
      'Daily Market Prices',
      'Geospatial Analytics',
      'Material Management',
      'Locality Management',
      'E-Waste Management',
      'Collection Analytics',
      'Market Intelligence',
    ]) {
      expect(find.text(label), findsWidgets);
    }

    for (final entry in {
      'Material Management': '/api/platform/materials',
      'Locality Management': '/api/platform/localities',
      'E-Waste Management': '/api/platform/admin/ewaste/partners',
    }.entries) {
      await tester.ensureVisible(find.text(entry.key).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(entry.key).first);
      await tester.pumpAndSettle();
      expect(requested, contains(entry.value));
    }
    await tester.ensureVisible(find.text('Geospatial Analytics').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Geospatial Analytics').first);
    await tester.pumpAndSettle();
    expect(requested, contains('/api/pickups/heatmap'));
    expect(
        find.ancestor(
            of: find.byType(CollectionIntelligence),
            matching: find.byType(AdminDashboard)),
        findsOneWidget);
    expect(requested, isNot(contains('/api/platform/intelligence/clusters')));

    await tester.ensureVisible(find.text('Pickup Management').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pickup Management').first);
    await tester.pumpAndSettle();
    expect(requested, contains('/api/platform/admin/pickups'));

    await tester.ensureVisible(find.text('Daily Market Prices').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daily Market Prices').first);
    await tester.pumpAndSettle();
    expect(find.text('Your account does not have permission for this module.'),
        findsOneWidget);
    expect(find.text('Manage market prices'), findsNothing);
    await tester.tap(find.text('Local Price Board'));
    await tester.pumpAndSettle();
    expect(requested, contains('/api/prices/published'));
    Navigator.of(tester
            .element(find.text('No verified reference rates are available.')))
        .pop();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Collection Analytics').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Collection Analytics').first);
    await tester.pumpAndSettle();
    expect(find.text('Your account does not have permission for this module.'),
        findsOneWidget);
    expect(requested, isNot(contains('/api/platform/admin/reports')));
    expect(requested, isNot(contains('/api/prices/submissions')));
    final account = find.text('Account and security').first;
    await tester.ensureVisible(account);
    await tester.pumpAndSettle();
    await tester.tap(account);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Activity Logs'));
    await tester.pumpAndSettle();
    expect(requested, contains('/api/platform/admin/audit-logs'));
  });

  testWidgets(
      'compact Admin navigation identifies a legacy API without calling unavailable endpoints',
      (tester) async {
    tester.view.physicalSize = const Size(420, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = SessionController(authService: _SessionProfile());
    addTearDown(session.dispose);
    await session.restoreSession();
    final requested = <String>[];
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
        requested.add(request.path);
        handler.resolve(Response(
          requestOptions: request,
          data: request.path.endsWith('/capabilities')
              ? {'accounts': true, 'pickups': true}
              : {'households': 1},
        ));
      }));
    await tester.pumpWidget(
        _app(AdminDashboard(session: session, api: AdminApi(dio: dio))));
    await tester.pumpAndSettle();
    expect(
        find.textContaining('missing platform capabilities'), findsOneWidget);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Daily Market Prices').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daily Market Prices').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('missing platform capabilities'), findsWidgets);
    expect(find.text('Your account does not have permission for this module.'),
        findsNothing);
    expect(requested,
        ['/api/auth/admin/capabilities', '/api/auth/admin/overview']);
  });

  testWidgets(
      'Bulk editor renders the booking catalog and submits only edited rates',
      (tester) async {
    tester.view.physicalSize = const Size(1100, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Map<String, dynamic>? published;
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
        if (request.path == '/api/prices/publish-batch') {
          published = request.data as Map<String, dynamic>;
        }
        final data = switch (request.path) {
          '/api/platform/materials' => {
              'materials': [
                for (final material in ScrapMaterial.standardMaterials)
                  {
                    'material_id': material.id.toLowerCase(),
                    'quality_grades': ['standard']
                  },
              ],
            },
          '/api/platform/localities' => {'localities': []},
          '/api/prices/published' => {
              'prices': [
                {
                  'material_id': 'newspaper',
                  'rate_per_kg': 8,
                  'price_id': 'paper-v1',
                  'published_at': '2026-01-02T00:00:00Z'
                },
                {
                  'material_id': 'cardboard',
                  'rate_per_kg': 4,
                  'price_id': 'card-v1'
                },
              ]
            },
          _ => {'count': 2},
        };
        handler.resolve(Response(requestOptions: request, data: data));
      }));
    await tester.pumpWidget(_app(DailyPriceEditor(dio: dio)));
    await tester.pumpAndSettle();
    for (final material in ScrapMaterial.standardMaterials) {
      expect(find.byKey(ValueKey(material.id)), findsOneWidget);
    }
    final newspaper = find.byKey(const ValueKey('newspaper'));
    expect(tester.widget<TextFormField>(newspaper).controller!.text, '8.00');
    await tester.enterText(newspaper, '9');
    await tester.pump();
    final pet = find.byKey(const ValueKey('PET_plastic'));
    await tester.ensureVisible(pet);
    await tester.pumpAndSettle();
    await tester.enterText(pet, '12');
    await tester.pumpAndSettle();
    expect(tester.widget<TextFormField>(pet).controller!.text, '12');
    await tester.tap(find.text('Publish Daily Prices'));
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    await tester.enterText(
        find.descendant(of: dialog, matching: find.byType(TextFormField)).first,
        'Market fixture');
    await tester.tap(find.descendant(
        of: dialog, matching: find.text('Publish Daily Prices')));
    await tester.pumpAndSettle();
    expect(published, containsPair('source_name', 'Market fixture'));
    expect(
        published,
        containsPair('rates', [
          {
            'material_id': 'newspaper',
            'rate_per_kg': 9.0,
            'expected_price_id': 'paper-v1'
          },
          {
            'material_id': 'pet_plastic',
            'rate_per_kg': 12.0,
            'expected_price_id': null
          },
        ]));
  });

  for (final size in [const Size(1200, 850), const Size(390, 800)]) {
    testWidgets('Daily editor restores category drafts at ${size.width}px',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(_app(DailyPriceEditor(
        embedded: true,
        dio: _dailyPricesFixture([
          {'material_id': 'newspaper', 'rate_per_kg': 8.5, 'price_id': 'v1'},
          {'material_id': 'old_books', 'rate_per_kg': null},
          {'material_id': 'cardboard'},
        ]),
      )));
      await tester.pumpAndSettle();
      final newspaper = find.byKey(const ValueKey('newspaper'));
      final cardboard = find.byKey(const ValueKey('cardboard'));
      expect(tester.widget<TextFormField>(newspaper).controller!.text, '8.50');
      expect(tester.widget<TextFormField>(cardboard).controller!.text, isEmpty);
      await tester.ensureVisible(newspaper);
      await tester.enterText(newspaper, '9.25');
      await tester.ensureVisible(cardboard);
      await tester.enterText(cardboard, '4');
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      for (final category in ScrapMaterialCategory.values) {
        final tile = find.byKey(ValueKey(category));
        await tester.scrollUntilVisible(tile, 150,
            scrollable: find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first);
        final header =
            find.descendant(of: tile, matching: find.byType(ListTile));
        await Scrollable.ensureVisible(tester.element(header), alignment: .25);
        await tester.pumpAndSettle();
        await tester.tap(header);
        await tester.pumpAndSettle();
        final materials = ScrapMaterial.standardMaterials
            .where((material) => material.category == category);
        for (final material in materials) {
          expect(find.byKey(ValueKey(material.id)), findsNothing);
        }
        await Scrollable.ensureVisible(tester.element(header), alignment: .25);
        await tester.pumpAndSettle();
        await tester.tap(header);
        await tester.pumpAndSettle();
        for (final material in materials) {
          expect(find.byKey(ValueKey(material.id)), findsOneWidget);
          expect(find.descendant(of: tile, matching: find.text(material.name)),
              findsOneWidget);
          expect(
              find.descendant(of: tile, matching: find.byIcon(material.icon)),
              findsWidgets);
        }
        expect(tester.takeException(), isNull);
      }
      final searchField = find.byWidgetPredicate((widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'Search scrap materials');
      await tester.scrollUntilVisible(searchField, -200,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first);
      await tester.enterText(searchField, 'cardboard');
      await tester.pumpAndSettle();
      expect(newspaper, findsNothing);
      expect(tester.widget<TextFormField>(cardboard).controller!.text, '4');
      await tester.enterText(searchField, '');
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(tester.element(searchField),
          alignment: .25);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Changed rates only'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('old_books')), findsNothing);
      expect(tester.widget<TextFormField>(newspaper).controller!.text, '9.25');
      expect(tester.widget<TextFormField>(cardboard).controller!.text, '4');
      await tester.ensureVisible(newspaper);
      await tester.enterText(newspaper, '1.123');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish Daily Prices'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final invalidRate in [true, '8.50', double.infinity]) {
    testWidgets('Malformed published rate fails safely: $invalidRate',
        (tester) async {
      await tester.pumpWidget(_app(DailyPriceEditor(
        dio: _dailyPricesFixture([
          {'material_id': 'newspaper', 'rate_per_kg': invalidRate},
        ]),
      )));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final button = find.widgetWithText(FilledButton, 'Publish Daily Prices');
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
    });
  }

  testWidgets('DBSCAN starts only after authorized Admin confirmation',
      (tester) async {
    final requests = <String>[];
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
        requests.add('${request.method} ${request.path}');
        handler.resolve(Response(requestOptions: request, data: {
          'localities': [],
          'clusters': [],
          'heatmap_points': [],
        }));
      }));
    await tester.pumpWidget(
        _app(CollectionIntelligence(canViewClusters: true, dio: dio)));
    await tester.pumpAndSettle();
    expect(find.text('Run DBSCAN'), findsNothing);
    await tester.tap(find.text('Stored DBSCAN clusters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run DBSCAN'));
    await tester.pumpAndSettle();
    expect(requests, isNot(contains('POST /api/pickups/cluster')));
    await tester.tap(find.widgetWithText(FilledButton, 'Run DBSCAN'));
    await tester.pumpAndSettle();
    expect(requests.where((path) => path == 'POST /api/pickups/cluster'),
        hasLength(1));
    expect(requests.last, 'GET /api/platform/intelligence/clusters');
  });

  testWidgets(
      'Collection Intelligence keeps maps visible and labels historical forecasts',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
        final period = {
          'forecast_week_start': '2020-11-09',
          'forecast_week_end': '2020-11-15'
        };
        final payload = switch (request.path) {
          '/api/platform/localities' => {
              'localities': [
                {'locality_id': 'cowl_bazar', 'locality_name': 'Cowl Bazar'}
              ],
            },
          '/api/pickups/heatmap' => {
              'matching_request_count': 2,
              'locality_counts': {'cowl_bazar': 2},
              'material_counts': {'newspaper': 2},
              'heatmap_points': [
                {
                  'latitude': 15.14,
                  'longitude': 76.92,
                  'locality_id': 'cowl_bazar'
                },
                {
                  'latitude': 15.14001,
                  'longitude': 76.92001,
                  'locality_id': 'cowl_bazar'
                },
              ],
            },
          '/api/platform/intelligence/clusters' => {
              'clustering_run_id': 'latest',
              'count': 0,
              'clusters': [],
              'noise_count': 1,
              'unclustered_count': 1,
              'eligible_point_count': 2,
              'parameters': {'eps_metres': 500, 'min_samples': 2},
              'points': [
                {'latitude': 15.14, 'longitude': 76.92, 'status': 'noise'},
                {
                  'latitude': 15.15,
                  'longitude': 76.92,
                  'status': 'unclustered'
                },
              ],
            },
          '/api/forecast' => {
              'data_source': 'synthetic_prototype',
              'localities': [
                {
                  ...period,
                  'locality_id': 'DEMO_AREA_01',
                  'predicted_collection_kg_next_7_days': 7.5
                },
                {
                  ...period,
                  'locality_id': 'DEMO_AREA_02',
                  'predicted_collection_kg_next_7_days': 20
                },
              ],
              'materials': [
                {
                  ...period,
                  'material_type': 'newspaper',
                  'predicted_collection_kg_next_7_days': 27.5
                },
              ],
            },
          _ => throw StateError(request.path),
        };
        handler.resolve(Response(requestOptions: request, data: payload));
      }));
    await tester.pumpWidget(
        _app(CollectionIntelligence(canViewClusters: true, dio: dio)));
    await tester.pumpAndSettle();
    final demandMap = tester.widget<CollectionMap>(find.byType(CollectionMap));
    expect(demandMap.points.single.count, 2);
    expect(demandMap.points.single.cell, hasLength(4));
    expect(find.text('Cowl Bazar'), findsOneWidget);

    await tester.tap(find.text('Stored DBSCAN clusters').first);
    await tester.pumpAndSettle();
    expect(tester.widget<CollectionMap>(find.byType(CollectionMap)).points,
        hasLength(2));
    expect(find.textContaining('No clusters match'), findsOneWidget);
    expect(find.text('DBSCAN noise'), findsWidgets);

    await tester.tap(find.text('Forecast'));
    await tester.pumpAndSettle();
    expect(find.text('Historical demonstration forecast'), findsOneWidget);
    expect(find.textContaining('2020-11-09'), findsOneWidget);
    expect(find.text('Forecast by locality'), findsOneWidget);
    expect(find.text('Forecast by material'), findsOneWidget);
    final table = find.byType(DataTable);
    expect(table, findsOneWidget);
    await tester.ensureVisible(table);
    await tester.pumpAndSettle();
    await tester
        .tap(find.descendant(of: table, matching: find.text('Locality')));
    await tester.pumpAndSettle();
    expect(tester.widget<DataTable>(table).sortColumnIndex, 0);
  });

  for (final role in ['trader', 'collector']) {
    testWidgets('$role activation requests OTP before setting a password',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final calls = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8000'));
      dio.interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
        calls.add(request);
        handler.resolve(Response<void>(requestOptions: request));
      }));
      await tester.pumpWidget(
          _app(CollectorInvitationScreen(trader: role == 'trader', dio: dio)));
      final fields = find.byType(TextFormField);
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.at(0), 'test-invitation-value-12345');
      await tester.enterText(fields.at(1), '9876543210');
      await tester.tap(find.text('Request verification code'));
      await tester.pumpAndSettle();
      expect(calls.single.path, '/api/auth/$role/activate/request-otp');
      expect((calls.single.data as Map).containsKey('password'), isFalse);
      await tester.enterText(fields.at(2), '123456');
      await tester.enterText(fields.at(3), 'TestPassword123!');
      await tester.tap(find.text('Activate invitation'));
      await tester.pumpAndSettle();
      expect(calls.last.path, '/api/auth/$role/activate');
      expect(find.textContaining('Your account is active'), findsOneWidget);
    });
  }

  testWidgets('trader application verifies mobile and shows pending approval',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final requests = <RequestOptions>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8000'))
      ..interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
        requests.add(request);
        handler.resolve(Response(
          requestOptions: request,
          data: {
            'account_status': request.path.endsWith('/verify')
                ? 'pending_approval'
                : 'pending_phone'
          },
        ));
      }));
    await tester.pumpWidget(_app(TraderApplicationScreen(dio: dio)));
    final fields = find.byType(TextFormField);
    for (final (index, value) in [
      'Test Applicant',
      'Test Business',
      'Ballari Karnataka',
      '9876543210',
      'TestPassword123!'
    ].indexed) {
      await tester.enterText(fields.at(index), value);
    }
    await tester.tap(find.text('Submit application'));
    await tester.pumpAndSettle();
    expect(requests.single.path, '/api/auth/trader/apply');
    await tester.enterText(fields.first, '123456');
    await tester.tap(find.widgetWithText(SwButton, 'Mobile verification code'));
    await tester.pumpAndSettle();
    expect(requests.last.path, '/api/auth/otp/verify');
    expect(find.textContaining('Your application is awaiting review'),
        findsOneWidget);
  });
}

Dio _dailyPricesFixture(List<Map<String, dynamic>> prices) => Dio()
  ..interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
    final data = switch (request.path) {
      '/api/platform/materials' => {
          'materials': [
            for (final material in ScrapMaterial.standardMaterials)
              {
                'material_id': material.id.toLowerCase(),
                'active': true,
                'quality_grades': ['standard'],
              },
          ],
        },
      '/api/platform/localities' => {'localities': []},
      '/api/prices/published' => {'prices': prices},
      _ => throw StateError('Unexpected request: ${request.path}'),
    };
    handler.resolve(Response(requestOptions: request, data: data));
  }));
