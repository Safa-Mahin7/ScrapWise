import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scrapwise/features/admin/managed_invitation_dialog.dart';
import 'package:scrapwise/features/auth/services/auth_service.dart';
import 'package:scrapwise/features/auth/services/session_controller.dart';
import 'package:scrapwise/features/trader/trader_dashboard.dart';
import 'package:scrapwise/l10n/app_localizations.dart';

class _TraderAuth extends AuthService {
  @override
  Future<Map<String, dynamic>?> restoreSession() async => {
        'user_id': 'trader-fixture',
        'full_name': 'Test Trader',
        'role': 'trader',
        'status': 'active',
        'phone_verified': true,
      };
}

void main() {
  testWidgets('Trader invitation copies its one-time code on demand',
      (tester) async {
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ManagedInvitationDialog(
          copyCode: true,
          submit: (_) async => {
                'invitation_token': 'fixture-invitation-code',
              }),
    ));
    await tester.enterText(
        find.byType(TextFormField).at(0), 'Fixture Collector');
    await tester.enterText(find.byType(TextFormField).at(1), '+919876543210');
    await tester.tap(find.widgetWithText(FilledButton, 'Create invitation'));
    await tester.pumpAndSettle();
    expect(copied, isNull);
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(copied, 'fixture-invitation-code');
    expect(find.text('Invitation code copied'), findsOneWidget);
  });

  testWidgets(
      'Trader assigns a displayed opportunity after explicit confirmation',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = SessionController(authService: _TraderAuth());
    addTearDown(session.dispose);
    await session.restoreSession();

    final writes = <RequestOptions>[];
    final dio = Dio()
      ..interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
        if (request.method == 'POST') writes.add(request);
        final data = switch (request.path) {
          '/api/revenue-rewards/trader/fees' => {
              'fee_per_pickup': 0,
              'household_fees_withheld': 5.50,
              'settlement_due': 5.50,
              'total_paid': 0,
            },
          '/api/platform/trader/workspace' => {
              'eligible_count': 1,
              'active_assignments': 0,
              'active_collectors': 1,
              'pending_invitations': 0,
              'opportunities': [
                {
                  'request_id': 'fixture-job',
                  'locality_id': 'cowl_bazar',
                  'materials': ['newspaper'],
                  'preferred_date': '2026-11-29',
                  'preferred_time_slot': 'morning',
                }
              ],
            },
          '/api/platform/trader/profile' => {
              'business_name': 'Fixture Traders',
              'service_profile_verified': true,
              'service_localities': ['cowl_bazar'],
              'supported_materials': ['newspaper'],
            },
          '/api/platform/localities' => {'localities': []},
          '/api/platform/trader/collectors' => {
              'collectors': [
                {
                  'user_id': 'collector-fixture',
                  'full_name': 'Fixture Collector',
                  'active_assigned_jobs': 0,
                }
              ],
            },
          _ => <String, dynamic>{},
        };
        handler.resolve(Response(requestOptions: request, data: data));
      }));
    await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: TraderDashboard(session: session, dio: dio),
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Eligible pickups').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('fixture-job'), findsOneWidget);
    await tester.tap(find.byTooltip('Assign collector'));
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Fixture Collector').last);
    await tester.pumpAndSettle();
    final button = find.widgetWithText(FilledButton, 'Assign collector');
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(writes.single.path, '/api/pickups/fixture-job/assignment');
    expect(writes.single.data, {'collector_id': 'collector-fixture'});
    await tester.tap(find.widgetWithText(ListTile, 'Fee settlements').first);
    await tester.pumpAndSettle();
    expect(find.text('Trader fee per pickup'), findsOneWidget);
    expect(find.text('₹0.00'), findsWidgets);
    expect(find.text('₹5.50'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
