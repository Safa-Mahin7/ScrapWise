import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:scrapwise/core/theme/app_theme.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scrapwise/features/admin/admin_api.dart';
import 'package:scrapwise/features/admin/admin_dashboard.dart';
import 'package:scrapwise/features/auth/services/auth_service.dart';
import 'package:scrapwise/features/auth/services/session_controller.dart';
import 'package:scrapwise/features/household/models/scrap_material.dart';
import 'package:scrapwise/l10n/app_localizations.dart';

import 'admin_visual_fonts_stub.dart'
    if (dart.library.js_interop) 'admin_visual_fonts_web.dart';

class _AdminFixture extends AuthService {
  @override
  Future<Map<String, dynamic>?> restoreSession() async => {
        'user_id': 'visual-fixture',
        'full_name': 'Fixture Admin',
        'role': 'admin',
        'status': 'active',
        'phone_verified': true,
      };
}

Map<String, dynamic> _fixture(String path, bool populated) {
  final period = {
    'forecast_week_start': '2026-11-09',
    'forecast_week_end': '2026-11-15'
  };
  final prices = <Map<String, dynamic>>[
    if (populated)
      for (final (i, date)
          in ['2026-11-25', '2026-11-23', '2026-11-20'].indexed)
        {
          'price_id': 'fixture-$i',
          'effective_date': date,
          'published_at': '${date}T00:00:00Z',
          'market_stage': 'household_buying',
          'source_name': 'Fixture market source',
          'rate_per_kg': 12.0 - i,
          'locality_id': 'ballari_general',
          'quality_grade': 'standard',
          'material_id': 'newspaper',
        },
  ];
  return switch (path) {
    '/api/auth/admin/capabilities' => {
        'accounts': true,
        'pickups': true,
        'prices': true,
        'clusters': true,
        'reports': true,
      },
    '/api/auth/admin/overview' => {
        'households': populated ? 24 : 0,
        'traders': populated ? 3 : 0,
        'collectors': populated ? 8 : 0,
        'pickups': populated ? 2 : 0,
        'assigned_pickups': 0,
        'transactions': 0,
        'confirmed': populated ? 1 : 0,
        'disputed': 0,
      },
    '/api/platform/materials' => {
        'materials': [
          for (final material in ScrapMaterial.standardMaterials)
            {
              'material_id': material.id.toLowerCase(),
              'label': material.name,
              'category': material.category.name,
              'active': true,
              'quality_grades': ['standard']
            },
        ]
      },
    '/api/platform/localities' => {
        'localities': [
          {
            'locality_id': 'cowl_bazar',
            'locality_name': 'Cowl Bazar',
            'active': true
          },
        ]
      },
    '/api/pickups/heatmap' => {
        'heatmap_points': [
          if (populated)
            for (final lat in [15.14, 15.14001])
              {
                'latitude': lat,
                'longitude': 76.92,
                'locality_id': 'cowl_bazar'
              },
        ],
        'locality_counts': {if (populated) 'cowl_bazar': 2},
        'material_counts': {if (populated) 'newspaper': 2}
      },
    '/api/platform/intelligence/clusters' => {
        'count': 0,
        'clusters': [],
        'points': [],
        'eligible_point_count': 0,
        'noise_count': 0,
      },
    '/api/forecast' => {
        'data_source': 'synthetic_prototype',
        'localities': [
          if (populated)
            {
              ...period,
              'locality_id': 'DEMO_AREA_01',
              'predicted_collection_kg_next_7_days': 28.0
            },
        ],
        'materials': [
          if (populated)
            {
              ...period,
              'material_type': 'newspaper',
              'predicted_collection_kg_next_7_days': 28.0
            },
        ],
      },
    '/api/platform/intelligence/evaluation' => {
        'available': populated,
        'sources': ['synthetic'],
        'start': '2026-06-15',
        'end': '2026-10-26',
        'sample_size': 3,
        'bias_kg': 0.1,
        'metrics': {'MAE': 0.25, 'RMSE': 0.34, 'R2': 0.82},
        'points': [
          {'actual': 1, 'predicted': 0.9},
          {'actual': 2, 'predicted': 1.7},
          {'actual': 3, 'predicted': 3.4}
        ],
      },
    '/api/platform/intelligence/quality' => {
        'pickup_records': populated ? 2 : 0,
        'invalid_geography': 0,
        'missing_schedule': 0,
        'unverified_localities': 0,
        'published_prices': prices.length
      },
    '/api/prices/history' => {'items': prices},
    '/api/prices/published' => {'prices': prices.take(1).toList()},
    '/api/platform/admin/reports' => {
        'start_date': '2026-11-01',
        'end_date': '2026-11-28',
        'outcomes': [
          if (populated) {'key': 'confirmed', 'collections': 1}
        ],
        'totals': [
          if (populated) {'weight_kg': 14.5, 'value_inr': 174}
        ],
        'by_material': [
          if (populated) {'key': 'newspaper', 'weight_kg': 14.5}
        ],
        'by_locality': [
          if (populated)
            {'key': 'cowl_bazar', 'collections': 1, 'weight_kg': 14.5}
        ],
        'by_day': [],
        'by_trader': [],
        'by_collector': [],
      },
    _ => {'items': [], 'has_more': false},
  };
}

Future<void> _capture(WidgetTester tester, String name) async {
  if (!kIsWeb || !const bool.fromEnvironment('ADMIN_CAPTURE')) return;
  final target = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('admin-capture-boundary')),
  );
  final shot = await tester.runAsync(() async {
    final image = await target.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return base64Encode(bytes!.buffer.asUint8List());
  });
  expect(shot, isNotNull);
  final raw = shot!;
  for (var at = 0; at < raw.length; at += 3000) {
    final end = at + 3000 < raw.length ? at + 3000 : raw.length;
    debugPrintSynchronously('ADMIN_PNG $name ${raw.substring(at, end)}');
  }
}

Future<ThemeData> _fixtureTheme(WidgetTester tester) async {
  final theme = AppTheme.light;
  if (!kIsWeb || !const bool.fromEnvironment('ADMIN_CAPTURE')) return theme;
  useReadableCaptureFonts();
  await tester.runAsync(() async {
    final client = Dio();
    try {
      for (final (family, file) in [
        ('QA Sans', 'arial.ttf'),
        ('QA Indic', 'Nirmala.ttc'),
        ('QA Arabic', 'segoeui.ttf'),
        ('MaterialIcons', 'MaterialIcons-Regular.otf'),
      ]) {
        final response = await client.get<List<int>>(
            Uri.base.resolve('/__adminqa/$file').toString(),
            options: Options(responseType: ResponseType.bytes));
        final loader = FontLoader(family)
          ..addFont(Future.value(
              ByteData.sublistView(Uint8List.fromList(response.data!))));
        await loader.load();
      }
    } finally {
      client.close();
    }
  });
  return theme.copyWith(
      textTheme: theme.textTheme.apply(
          fontFamily: 'QA Sans',
          fontFamilyFallback: ['QA Indic', 'QA Arabic']));
}

void main() {
  testWidgets('Admin command center sections render inside the desktop shell',
      (tester) async {
    final session = SessionController(authService: _AdminFixture());
    addTearDown(session.dispose);
    await session.restoreSession();
    final theme = await _fixtureTheme(tester);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(
          onRequest: (request, handler) => handler.resolve(Response(
              requestOptions: request, data: _fixture(request.path, true)))));
    await tester.pumpWidget(RepaintBoundary(
        key: const ValueKey('admin-capture-boundary'),
        child: MaterialApp(
          theme: theme,
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AdminDashboard(session: session, api: AdminApi(dio: dio)),
        )));
    await tester.pumpAndSettle();
    for (final name in [
      'overview',
      'intelligence',
      'predictive',
      'marketIntelligence',
      'reports',
      'performance',
      'users',
      'traders',
      'collectors',
      'pickups',
      'prices',
      'materials',
      'localities',
      'ewaste',
      'invitations',
      'quality',
      'account',
    ]) {
      final tile = find.byKey(ValueKey('admin-nav-$name'));
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.byType(AdminDashboard), findsOneWidget);
      expect(find.text('ScrapWise'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: name);
      await _capture(tester, name);
    }
  });

  testWidgets(
      'Admin shell lays out desktop tablet and translated mobile states',
      (tester) async {
    final session = SessionController(authService: _AdminFixture());
    addTearDown(session.dispose);
    await session.restoreSession();
    final theme = await _fixtureTheme(tester);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(
          onRequest: (request, handler) => handler.resolve(Response(
              requestOptions: request, data: _fixture(request.path, false)))));
    for (final (size, locale) in [
      (const Size(1920, 1080), 'en'),
      (const Size(1366, 768), 'en'),
      (const Size(820, 1050), 'kn'),
      (const Size(390, 844), 'hi'),
      (const Size(390, 844), 'te'),
      (const Size(390, 844), 'ur'),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(RepaintBoundary(
          key: const ValueKey('admin-capture-boundary'),
          child: MaterialApp(
            theme: theme,
            debugShowCheckedModeBanner: false,
            key: ValueKey(locale + size.toString()),
            locale: Locale(locale),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: AdminDashboard(session: session, api: AdminApi(dio: dio)),
          )));
      await tester.pumpAndSettle();
      expect(find.byType(AdminDashboard), findsOneWidget);
      if (size.width < 850) {
        final state = tester.state<ScaffoldState>(find.byType(Scaffold).first);
        state.openDrawer();
        await tester.pumpAndSettle();
        expect(find.byType(Drawer), findsOneWidget);
      }
      if (locale == 'ur') {
        expect(Directionality.of(tester.element(find.byType(Drawer))),
            TextDirection.rtl);
      }
      expect(tester.takeException(), isNull, reason: locale);
      await _capture(tester, 'layout-${size.width.toInt()}-$locale');
    }
  });
}
