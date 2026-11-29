import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scrapwise/features/trader/inventory_workspace.dart';
import 'package:scrapwise/l10n/app_localizations.dart';

void main() {
  Widget build(Dio dio, {bool admin = false, Locale? locale}) => MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: InventoryWorkspace(dio: dio, admin: admin)),
      );

  testWidgets('Trader explicitly records receipt with a stable operation ID',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final writes = <Map<String, dynamic>>[];
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(
        onRequest: (request, handler) {
          if (request.method == 'POST') {
            writes.add(request.data as Map<String, dynamic>);
          }
          handler.resolve(Response(requestOptions: request, data: {
            'balances': [],
            'items': [],
            'pending': [
              if (writes.isEmpty)
                {
                  'transaction_id': 'source-fixture',
                  'collector_id': 'collector-fixture',
                  'material_id': 'newspaper',
                  'line': 0,
                  'remaining_grams': 2500,
                },
            ],
          }));
        },
      ));
    await tester.pumpWidget(build(dio));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Awaiting receipt'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Stock in'));
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    await tester.enterText(find.byType(TextFormField).first, '2.5');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(writes.single, containsPair('transaction_id', 'source-fixture'));
    expect(writes.single, containsPair('kg', '2.5'));
    expect(writes.single['operation_id'], isNotEmpty);
    expect(find.textContaining('source-fixture'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Stock register renders server paise and valuation basis',
      (tester) async {
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(
        onRequest: (request, handler) {
          handler.resolve(Response(requestOptions: request, data: {
            'balances': [
              {
                'material_id': 'newspaper',
                'grams': 1250,
                'estimated_paise': 1250,
                'price': {
                  'rate_per_kg': 10,
                  'market_stage': 'household_buying',
                  'effective_date': '2026-11-29',
                  'source_name': 'Fixture market',
                },
              },
              {'material_id': 'glass', 'grams': 750},
            ],
            'pending_summary': {'count': 1, 'grams': 500},
            'outgoing_grams': 250,
          }));
        },
      ));
    await tester.pumpWidget(build(dio));
    await tester.pumpAndSettle();
    expect(find.textContaining('Procurement-reference value'), findsOneWidget);
    expect(find.textContaining('Fixture market'), findsOneWidget);
    expect(find.textContaining('₹12.50'), findsOneWidget);
    expect(find.text('No published rate'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Admin inventory is read only with compact Urdu layout',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final paths = <String>[];
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(
        onRequest: (request, handler) {
          paths.add(request.path);
          handler.resolve(Response(requestOptions: request, data: {
            'trader_count': 1,
            'balances': [
              {'material_id': 'newspaper', 'grams': 1250}
            ],
            'items': [],
            'trends': [],
          }));
        },
      ));
    await tester
        .pumpWidget(build(dio, admin: true, locale: const Locale('ur')));
    await tester.pumpAndSettle();
    expect(paths, ['/api/platform/admin/inventory']);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(Directionality.of(tester.element(find.byType(InventoryWorkspace))),
        TextDirection.rtl);
    expect(tester.takeException(), isNull);
  });
}
