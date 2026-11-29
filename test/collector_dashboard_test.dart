import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scrapwise/features/auth/services/auth_service.dart';
import 'package:scrapwise/features/auth/services/session_controller.dart';
import 'package:scrapwise/features/collector/collector_dashboard.dart';
import 'package:scrapwise/l10n/app_localizations.dart';

class _CollectorAuth extends AuthService {
  @override
  Future<Map<String, dynamic>?> restoreSession() async => {
        'user_id': 'collector-fixture',
        'full_name': 'Fixture Collector',
        'role': 'collector',
        'status': 'active',
        'phone_verified': true,
      };
}

Future<void> mountCollector(WidgetTester tester, Dio dio,
    {String language = 'en', Size size = const Size(390, 844)}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final session = SessionController(authService: _CollectorAuth());
  addTearDown(session.dispose);
  await session.restoreSession();
  await tester.pumpWidget(ProviderScope(
    child: MaterialApp(
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CollectorDashboard(session: session, dio: dio),
    ),
  ));
  await tester.pumpAndSettle();
}

const _pickup = {
  'request_id': 'pickup-fixture',
  'household_id': 'household-fixture',
  'locality_id': 'cowl_bazar',
  'preferred_date': '2026-11-29',
  'preferred_time_slot': 'morning',
  'notes': 'Pickup address',
  'materials': ['newspaper'],
};

void main() {
  for (final language in ['en', 'kn', 'hi', 'te', 'ur']) {
    testWidgets('Collector empty assignments in $language', (tester) async {
      final dio = Dio()
        ..interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
          handler.resolve(
              Response(requestOptions: request, data: <String, dynamic>{
            'pickups': [],
            'records': [],
            'confirmed_count': 0,
          }));
        }));
      await mountCollector(tester, dio,
          language: language,
          size:
              language == 'en' ? const Size(1440, 900) : const Size(360, 780));
      final navigation = find.byType(NavigationBar);
      final context = tester.element(navigation);
      final labels = AppLocalizations.of(context);
      expect(Directionality.of(context),
          language == 'ur' ? TextDirection.rtl : TextDirection.ltr);
      await tester.tap(find.descendant(
          of: navigation, matching: find.text(labels.hhPickups)));
      await tester.pumpAndSettle();
      expect(find.text(labels.collectorEmpty), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'Missing coordinates and price, validation and retry preserve input',
      (tester) async {
    final writes = <Map<String, dynamic>>[];
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
        if (request.method == 'POST') {
          writes.add(request.data as Map<String, dynamic>);
          if (writes.length == 1) {
            handler.reject(DioException(
                requestOptions: request,
                type: DioExceptionType.connectionError));
            return;
          }
        }
        final data = switch (request.path) {
          '/api/platform/collector/pickups' => {
              'pickups': writes.length > 1 ? [] : [_pickup],
            },
          '/api/prices/published' => {'prices': []},
          _ => <String, dynamic>{'records': [], 'confirmed_count': 0},
        };
        handler.resolve(Response(requestOptions: request, data: data));
      }));
    await mountCollector(tester, dio);
    await tester.tap(find.widgetWithText(FilledButton, 'My Pickups'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<OutlinedButton>(
                find.widgetWithText(OutlinedButton, 'Get Directions'))
            .onPressed,
        isNull);
    expect(find.text('Pickup address'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Collect Scrap'));
    await tester.pumpAndSettle();
    expect(find.text('No published rate'), findsOneWidget);
    final complete = find.widgetWithText(FilledButton, 'Complete Collection');
    await tester.tap(complete);
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '0');
    await tester.enterText(fields.at(1), '-1');
    await tester.tap(complete);
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.enterText(fields.at(0), '2.5');
    await tester.enterText(fields.at(1), '12');
    for (var attempt = 0; attempt < 2; attempt++) {
      await tester.tap(complete);
      await tester.pumpAndSettle();
      expect(find.text('2.50 kg · ₹30.00'), findsWidgets);
      await tester.tap(
          find.descendant(of: find.byType(AlertDialog), matching: complete));
      await tester.pumpAndSettle();
      if (attempt == 0) {
        expect(find.text('2.5'), findsOneWidget);
        expect(find.text('12'), findsOneWidget);
      }
    }
    expect(writes, hasLength(2));
    expect(writes.last['materials'], [
      {
        'material_type': 'newspaper',
        'actual_weight_kg': 2.5,
        'agreed_rate_per_kg': 12.0
      },
    ]);
    expect(
        find.text('Collection submitted. Waiting for Household confirmation.'),
        findsOneWidget);
    expect(find.text('No pickups assigned yet.'), findsOneWidget);
  });

  testWidgets('History reflects Household state and keeps receipt in detail',
      (tester) async {
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(
        onRequest: (request, handler) {
          final data = switch (request.path) {
            '/api/platform/collector/pickups' => {'pickups': []},
            '/api/platform/collector/history/confirmed/receipt' => {
                'receipt_recorded': true
              },
            _ => {
                'confirmed_count': 1,
                'records': [
                  for (final status in [
                    'confirmed',
                    'disputed',
                    'awaiting_household_confirmation'
                  ])
                    {
                      'transaction_id': status,
                      'transaction_status': status,
                      'locality_id': 'cowl_bazar',
                      'weighed_at': '2026-11-29T08:00:00Z',
                      'total_amount': 30,
                      'materials': [
                        {'material_type': 'newspaper', 'actual_weight_kg': 2.5}
                      ],
                    },
                ]
              },
          };
          handler.resolve(Response(requestOptions: request, data: data));
        },
      ));
    await mountCollector(tester, dio);
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('History')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Disputed'), findsOneWidget);
    expect(find.textContaining('Awaiting confirmation'), findsOneWidget);
    expect(find.text('Trader receipt recorded'), findsNothing);
    await tester.tap(find.textContaining('Confirmed').first);
    await tester.pumpAndSettle();
    expect(find.text('Trader receipt recorded'), findsOneWidget);
  });

  testWidgets('Assignment failure is distinct from an empty response',
      (tester) async {
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(
          onRequest: (request, handler) => handler.reject(DioException(
              requestOptions: request,
              type: DioExceptionType.connectionError))));
    await mountCollector(tester, dio);
    expect(find.byTooltip('Refresh'), findsOneWidget);
    expect(find.text('No pickups assigned yet.'), findsNothing);
  });
}
