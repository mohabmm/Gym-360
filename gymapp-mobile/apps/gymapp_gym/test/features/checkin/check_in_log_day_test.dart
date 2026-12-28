import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';
import 'package:gymapp_gym/features/checkin/presentation/providers/checkin_provider.dart';
import 'package:gymapp_gym/features/checkin/presentation/screens/check_in_log_screen.dart';

import '../../helpers/phone.dart';
import '../../integration/helpers/test_api_client.dart';

final _today = DateTime(2026, 12, 26);

/// One check-in as the server sends it: the time in UTC.
Map<String, dynamic> _checkIn(String name, DateTime localTime) => {
      'id': 'c-$name',
      'gymId': 'gym-1',
      'memberId': 'm-$name',
      'memberName': name,
      'method': 'QR',
      'checkedInAt': localTime.toUtc().toIso8601String(),
    };

/// The log was the gym's last 100 check-ins of any day, each shown with a time only, under
/// "today": yesterday evening's members looked like they came in today.
void main() {
  _oneDayTests();
  _wholeDayTests();
}

void _oneDayTests() {
  testWidgets('the log shows only the check-ins of the local day it names, and asks the server for that day', (tester) async {
    final t = buildTestApiClient();
    t.adapter.onGet(
      ApiEndpoints.checkInHistory(const GymId('gym-1')),
      respond: (_) => t.adapter.ok({
        'items': [
          _checkIn('Late Laila', DateTime(2026, 12, 26, 23, 59)),
          _checkIn('Early Omar', DateTime(2026, 12, 26, 0, 30)),
          _checkIn('Yesterday Yara', DateTime(2026, 12, 25, 23, 30)),
          _checkIn('Tomorrow Tarek', DateTime(2026, 12, 27, 0, 5)),
        ],
      }),
    );

    await pumpOnPhone(tester, const CheckInLogScreen(), overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      checkInLogDayProvider.overrideWithValue(_today),
    ], phone: const PhoneSetup(locale: 'en'));

    expect(find.text('Late Laila'), findsOneWidget);
    expect(find.text('Early Omar'), findsOneWidget, reason: 'just after midnight here is still yesterday in UTC');
    expect(find.text('Yesterday Yara'), findsNothing);
    expect(find.text('Tomorrow Tarek'), findsNothing);
    expect(tester.widget<Text>(find.byKey(const ValueKey('check-in-log-day'))).data, "Today's check-ins · Saturday 26 December");

    final asked = t.onlyRequest;
    expect(DateTime.parse(asked.q('from')!).toLocal(), _today);
    expect(DateTime.parse(asked.q('to')!).toLocal(), DateTime(2026, 12, 26, 23, 59, 59, 999));
  });

  // A tablet left open past midnight kept asking for, and naming, the day before.
  testWidgets('pulling the log down after midnight moves it on to the new day', (tester) async {
    final t = buildTestApiClient();
    t.adapter.onGet(
      ApiEndpoints.checkInHistory(const GymId('gym-1')),
      respond: (_) => t.adapter.ok([
        _checkIn('Late Laila', DateTime(2026, 12, 26, 23, 50)),
        _checkIn('Tomorrow Tarek', DateTime(2026, 12, 27, 0, 5)),
      ]),
    );
    var clock = _today;
    await pumpOnPhone(tester, const CheckInLogScreen(), overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      checkInLogDayProvider.overrideWith((ref) => clock),
    ]);
    expect(find.text('Late Laila'), findsOneWidget);

    clock = DateTime(2026, 12, 27);
    await tester.fling(find.text('Late Laila'), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();

    expect(find.text('Tomorrow Tarek'), findsOneWidget);
    expect(find.text('Late Laila'), findsNothing);
    expect(DateTime.parse(t.adapter.recorded.last.q('from')!).toLocal(), clock);
  });
}

void _wholeDayTests() {
  testWidgets('a day with no check-ins says so under the day it names', (tester) async {
    final t = buildTestApiClient();
    t.adapter.onGet(
      ApiEndpoints.checkInHistory(const GymId('gym-1')),
      respond: (_) => t.adapter.ok([_checkIn('Yesterday Yara', DateTime(2026, 12, 25, 18))]),
    );

    await pumpOnPhone(tester, const CheckInLogScreen(), overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      checkInLogDayProvider.overrideWithValue(_today),
    ]);

    expect(find.text('لا يوجد حضور اليوم'), findsOneWidget);
    expect(find.textContaining('حضور اليوم ·'), findsOneWidget);
    expect(find.text('Yesterday Yara'), findsNothing);
  });

  // Only the last 100 were asked for: on a busy day the morning's members were not on the list.
  testWidgets('a day of more than a hundred check-ins shows all of them', (tester) async {
    final t = buildTestApiClient();
    t.adapter.onGet(
      ApiEndpoints.checkInHistory(const GymId('gym-1')),
      respond: (asked) => t.adapter.ok({
        'items': [_checkIn(asked.q('page') == '1' ? 'Evening Eman' : 'Morning Mona', DateTime(2026, 12, 26, 12))],
        'page': int.parse(asked.q('page')!),
        'pageSize': 100,
        'totalCount': 101,
        'totalPages': 2,
      }),
    );

    await pumpOnPhone(tester, const CheckInLogScreen(), overrides: [
      apiClientProvider.overrideWithValue(t.apiClient),
      checkInLogDayProvider.overrideWithValue(_today),
    ]);

    expect(find.text('Evening Eman'), findsOneWidget);
    expect(find.text('Morning Mona'), findsOneWidget);
  });
}
