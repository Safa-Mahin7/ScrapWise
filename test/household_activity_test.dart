import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scrapwise/features/household/services/household_api_service.dart';

void main() {
  test('activity and decisions use the account-scoped endpoints', () async {
    final calls = <RequestOptions>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8000'));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      calls.add(options);
      final Object? data = switch (options.path) {
        '/api/pickups/my' => [
            {
              'request_id': 'request-1',
              'household_id': 'household-1',
              'latitude': 15.145,
              'longitude': 76.922,
              'preferred_date': '2027-01-01',
              'preferred_time_slot': 'morning',
              'status': 'pending',
              'assigned_collector_id': 'collector-1',
              'materials': ['newspaper'],
            },
          ],
        '/api/transactions/my' => [
            {
              'transaction_id': 'transaction-1',
              'request_id': 'request-1',
              'transaction_status': 'awaiting_household_confirmation',
            },
          ],
        _ => null,
      };
      handler.resolve(Response(requestOptions: options, data: data));
    }));
    final service = HouseholdApiService(dio: dio);
    final pickup = (await service.fetchPersonalPickups()).single;
    expect(pickup.hasCoordinates, isTrue);
    expect(pickup.assignedCollectorId, 'collector-1');
    final record = (await service.fetchTransactions()).single;
    expect(record['request_id'], pickup.requestId);
    for (final confirm in [true, false]) {
      await service.decideTransaction(
        transactionId: record['transaction_id'] as String,
        householdId: pickup.householdId,
        confirm: confirm,
      );
    }
    expect(calls.map((call) => (call.method, call.path)), [
      ('GET', '/api/pickups/my'),
      ('GET', '/api/transactions/my'),
      ('POST', '/api/transactions/transaction-1/confirm'),
      ('POST', '/api/transactions/transaction-1/dispute'),
    ]);
    expect(calls.last.data, {'household_id': 'household-1'});
  });
}
