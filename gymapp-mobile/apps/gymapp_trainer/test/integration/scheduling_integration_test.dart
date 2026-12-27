import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/providers.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/availability_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/booking_requests_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/calendar_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/leave_management_screen.dart';
import 'package:gymapp_trainer/features/scheduling/presentation/screens/recurring_session_screen.dart';

import 'helpers/coach_page.dart';
import 'helpers/sample_payloads.dart';
import 'helpers/signed_in_coach.dart';
import 'helpers/test_api_client.dart';

/// The coach's schedule in a gym that takes bookings: working hours, requests, the calendar, weekly
/// sessions and time off. (These tests used to send the requests themselves, so the screens could
/// break without a failure.)
late TestApiClient t;

/// The days the server has as taken off.
late List<String> _daysOff;

final _today = DateUtils.dateOnly(DateTime.now());
DateTime _in(int days) => DateUtils.addDaysToDate(_today, days);

Map<String, dynamic> _session(String id, DateTime day, String status) => {
      ...Samples.session(id: id, status: status),
      'scheduledAt': day.add(const Duration(hours: 12)).toIso8601String(),
    };

Future<ProviderContainer> _coach(WidgetTester tester) async {
  final container = (await tester.runAsync(
    () => signedInCoach(t, overrides: [testModeProvider.overrideWith((ref) => false)]),
  ))!;
  addTearDown(container.dispose);
  return container;
}

void main() {
  setUp(() {
    t = buildTestApiClient();
    _daysOff = ['2027-03-05'];
    t.adapter
      ..onGet(ApiEndpoints.gymMembers(kGym), respond: (_) => t.adapter.ok({'items': [Samples.clientUser()], 'totalCount': 1}))
      ..onGet(ApiEndpoints.trainerAvailability,
          respond: (_) => t.adapter.ok({
                ...Samples.availability(),
                'blockedDates': [
                  for (final d in _daysOff) {'date': d, 'reason': null, 'autoNotifyClients': true},
                ],
              }))
      ..onPut(ApiEndpoints.trainerAvailability, respond: (_) => t.adapter.noContent());
  });
  _workingHoursTests();
  _bookingRequestTests();
  _calendarTests();
  _weeklySessionTests();
  _timeOffTests();
}

void _workingHoursTests() {
  Future<Map<String, dynamic>> save(WidgetTester tester) async {
    await tapAndSettle(tester, find.text('Save Availability'));
    return t.sent('PUT', '/api/v1/scheduling/availability').single.bodyAsMap!;
  }

  testWidgets('saving the working hours untouched sends back exactly what the server had', (tester) async {
    await openCoachPage(tester, await _coach(tester), const AvailabilityScreen());

    final saved = await save(tester);

    expect((saved['gymId'], saved['sessionDurationMinutes'], saved['bufferMinutes']), (kGymId, 45, 10));
    expect(saved['weeklySlots'], [
      {'dayOfWeek': 0, 'startTime': '10:00:00', 'endTime': '12:00:00'},
      {'dayOfWeek': 1, 'startTime': '18:00:00', 'endTime': '21:30:00'},
    ]);
    expect(find.text('open'), findsOneWidget, reason: 'back on the schedule');
  });

  testWidgets('removing one time leaves the others as they were', (tester) async {
    await openCoachPage(tester, await _coach(tester), const AvailabilityScreen());

    await tapAndSettle(tester, find.byIcon(Icons.close).first);

    expect((await save(tester))['weeklySlots'], [
      {'dayOfWeek': 1, 'startTime': '18:00:00', 'endTime': '21:30:00'},
    ]);
  });
}

void _bookingRequestTests() {
  final request = ApiEndpoints.sessionById(const SessionId('ask-1'));

  /// One waiting request from Mona until the coach answers it on [answerPath].
  Future<void> openRequests(WidgetTester tester, String answerPath) async {
    var waiting = true;
    t.adapter
      ..onGet(ApiEndpoints.sessions, respond: (_) => t.adapter.ok({
            'items': [if (waiting) _session('ask-1', _in(1), 'Pending')],
            'totalCount': waiting ? 1 : 0,
          }))
      ..onPost(answerPath, respond: (_) {
        waiting = false;
        return t.adapter.noContent();
      });
    await pumpCoachPage(tester, await _coach(tester), const BookingRequestsScreen());
    expect(find.text('Mona Ali'), findsOneWidget, reason: 'the coach sees who is asking');
  }

  testWidgets("only this coach's waiting requests are asked for, and accepting one confirms it", (tester) async {
    await openRequests(tester, '$request/confirm');
    final asked = t.requestWhere(method: 'GET', path: '/api/v1/scheduling/sessions');
    expect((asked.q('trainerId'), asked.q('status')), (kTrainerId, 'pending'));

    await tapAndSettle(tester, find.text('Accept'));

    expect(t.sent('POST', '/api/v1/scheduling/sessions/ask-1/confirm'), hasLength(1));
    expect(find.text('No pending requests'), findsOneWidget);
  });

  testWidgets('declining a request cancels it as this coach', (tester) async {
    await openRequests(tester, '$request/cancel');

    await tapAndSettle(tester, find.text('Decline'));

    expect(t.sent('POST', '/api/v1/scheduling/sessions/ask-1/cancel').single.bodyAsMap,
        {'cancelledBy': kTrainerId, 'reason': 'declined by trainer'});
    expect(t.sent('POST', '/api/v1/scheduling/sessions/ask-1/confirm'), isEmpty);
    expect(find.text('No pending requests'), findsOneWidget);
  });
}

void _calendarTests() {
  void serverHas({required List<Map<String, dynamic>> upcoming, List<Map<String, dynamic>>? past}) => t.adapter
    ..onGet(ApiEndpoints.upcomingSessions, respond: (_) => t.adapter.ok(upcoming))
    ..onGet(ApiEndpoints.sessions, respond: (_) => past == null ? t.adapter.error(500) : t.adapter.ok({'items': past}));

  Future<List<SessionModel>> calendar() async {
    final container = await signedInCoach(t);
    addTearDown(container.dispose);
    container.listen(calendarSessionsProvider, (_, __) {});
    return container.read(calendarSessionsProvider.future);
  }

  test('the calendar joins the last 30 days with what is coming, each session once and in order', () async {
    serverHas(
      upcoming: [_session('next', _in(2), 'Confirmed'), _session('today', _today, 'InProgress')],
      past: [_session('today', _today, 'Confirmed'), _session('old', _in(-9), 'Completed')],
    );

    final sessions = await calendar();

    expect([for (final s in sessions) (s.id, s.status)],
        [('old', 'Completed'), ('today', 'InProgress'), ('next', 'Confirmed')]);
    final asked = t.requestWhere(method: 'GET', path: '/api/v1/scheduling/sessions');
    expect((asked.q('from'), asked.q('to'), asked.q('trainerId')), (apiDate(_in(-30)), apiDate(_today), kTrainerId));
    expect(t.requestWhere(path: '/api/v1/scheduling/sessions/upcoming').q('role'), 'trainer');
  });

  test('past days that cannot load never hide what is coming', () async {
    serverHas(upcoming: [_session('next', _in(2), 'Confirmed')]);

    expect([for (final s in await calendar()) s.id], ['next']);
  });

  testWidgets("today's list shows who is coming, and only a session that can start offers it", (tester) async {
    serverHas(upcoming: [_session('a', _today, 'Confirmed'), _session('b', _in(1), 'Confirmed')],
        past: [_session('c', _today, 'Completed')]);

    await pumpCoachPage(tester, await _coach(tester), const CalendarScreen());

    expect(find.text('Mona Ali'), findsNWidgets(2), reason: "tomorrow's session is not on today's list");
    expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);
  });
}

void _weeklySessionTests() {
  testWidgets('weekly sessions are booked for the client, day, length and number the coach picked', (tester) async {
    t.adapter.onPost(ApiEndpoints.recurringSessions, respond: (_) => t.adapter.created(<Object>[]));
    await openCoachPage(tester, await _coach(tester), const RecurringSessionScreen());

    await tapAndSettle(tester, find.byType(DropdownButtonFormField<String>));
    await tapAndSettle(tester, find.text('Mona Ali').last);
    await tapAndSettle(tester, find.text('Monday'));
    await tapAndSettle(tester, find.text('Thursday').last);
    await tapAndSettle(tester, find.byIcon(Icons.remove_circle_outline).first);
    await tapAndSettle(tester, find.byIcon(Icons.add_circle_outline).last);
    await tapAndSettle(tester, find.text('Create Sessions'));

    expect(t.sent('POST', '/api/v1/scheduling/sessions/recurring').single.bodyAsMap, {
      'gymId': kGymId,
      'trainerId': kTrainerId,
      'memberId': kClientId,
      'dayOfWeek': 4,
      'time': '10:00:00',
      'durationMinutes': 45,
      'sessionType': 'PersonalTraining',
      'weeksAhead': 5,
    });
  });
}

void _timeOffTests() {
  String typed(DateTime d) => '${d.month}/${d.day}/${d.year}';

  /// Picks a leave from [from] to [to] by typing the dates.
  Future<void> addLeave(WidgetTester tester, DateTime from, DateTime to) async {
    await tapAndSettle(tester, find.text('Add Leave'));
    await tapAndSettle(tester, find.byIcon(Icons.edit_outlined));
    await tester.enterText(find.byType(TextField).first, typed(from));
    await tester.enterText(find.byType(TextField).last, typed(to));
    await tapAndSettle(tester, find.text('OK'));
  }

  void serverTakesDaysOff({String? failsOn}) => t.adapter.onPost(ApiEndpoints.blockDate, respond: (r) {
        final day = r.bodyAsMap!['date'] as String;
        if (day == failsOn) return t.adapter.error(503);
        if (_daysOff.contains(day)) return t.adapter.error(400, code: 'Scheduling.DateAlreadyBlocked');
        _daysOff.add(day);
        return t.adapter.noContent();
      });

  List<Object?> asked() =>
      [for (final r in t.sent('POST', '/api/v1/scheduling/availability/block-date')) r.bodyAsMap!['date']];

  testWidgets('a leave takes off each of its days, skipping one that is off already, and tells the clients', (tester) async {
    _daysOff = [apiDate(_in(4))];
    serverTakesDaysOff();
    await pumpCoachPage(tester, await _coach(tester), const LeaveManagementScreen());

    await addLeave(tester, _in(3), _in(5));

    expect(asked(), [apiDate(_in(3)), apiDate(_in(5))]);
    expect(t.sent('POST', ApiEndpoints.blockDate).first.bodyAsMap!['autoNotifyClients'], true);
    expect(find.byIcon(Icons.delete_outline), findsNWidgets(3), reason: 'all three days show as off');
  });

  testWidgets('a leave that stopped half way shows the days it took, and can be finished', (tester) async {
    _daysOff = [];
    serverTakesDaysOff(failsOn: apiDate(_in(4)));
    await pumpCoachPage(tester, await _coach(tester), const LeaveManagementScreen());

    await addLeave(tester, _in(3), _in(4));
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);

    await addLeave(tester, _in(3), _in(5));
    expect(asked().last, apiDate(_in(4)), reason: 'the first day is off already and is not asked for again');
  });

  testWidgets('a day taken back is open for booking again', (tester) async {
    t.adapter.onPost(ApiEndpoints.unblockDate, respond: (r) {
      _daysOff.remove(r.bodyAsMap!['date']);
      return t.adapter.noContent();
    });
    await pumpCoachPage(tester, await _coach(tester), const LeaveManagementScreen());

    await tapAndSettle(tester, find.byIcon(Icons.delete_outline));

    expect(t.sent('POST', '/api/v1/scheduling/availability/unblock-date').single.bodyAsMap,
        {'gymId': kGymId, 'date': '2027-03-05'});
    expect(find.text('No blocked dates'), findsOneWidget);
  });
}
