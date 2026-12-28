import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/core/router.dart';

import '../integration/helpers/coach_app.dart';
import '../integration/helpers/coach_page.dart';
import '../integration/helpers/sample_payloads.dart';
import '../integration/helpers/test_api_client.dart';

/// The schedule in a gym that takes bookings, in the whole coach app: working hours, days off, the
/// calendar and the requests waiting for an answer.
late TestApiClient t;

final _today = DateUtils.dateOnly(DateTime.now());

Future<CoachApp> _open(WidgetTester tester, String at) async {
  final app = await openCoachApp(tester, t, features: {FeatureFlagKeys.schedulingBooking});
  await tapAndSettle(tester, find.widgetWithText(NavigationDestination, 'Schedule'));
  if (at != AppRoutes.schedule) await app.go(at);
  return app;
}

/// Types a morning time in the open time picker and confirms it.
Future<void> _pickTime(WidgetTester tester, String hour, String minute) async {
  await tapAndSettle(tester, find.byIcon(Icons.keyboard_outlined));
  await tapAndSettle(tester, find.text('AM'));
  await tester.enterText(find.byType(TextField).first, hour);
  await tester.enterText(find.byType(TextField).last, minute);
  await tapAndSettle(tester, find.text('OK'));
}

/// Picks [from] up to [to] in the open date range picker, typed as on the keyboard.
Future<void> _pickDays(WidgetTester tester, DateTime from, DateTime to) async {
  await tapAndSettle(tester, find.byIcon(Icons.edit_outlined));
  final fields = find.byType(TextField);
  String typed(DateTime d) => '${d.month}/${d.day}/${d.year}';
  await tester.enterText(fields.first, typed(from));
  await tester.enterText(fields.last, typed(to));
  await tapAndSettle(tester, find.text('OK'));
}

void main() {
  setUp(() async {
    t = buildTestApiClient();
    await openPhoneStores();
  });
  group('working hours', _hoursTests);
  group('days off', _daysOffTests);
  group('the calendar', _calendarTests);
  group('a busy month', _busyMonthTests);
}

void _hoursTests() {
  setUp(() => t.adapter
    ..onGet(ApiEndpoints.trainerAvailability,
        respond: (_) => t.adapter.ok({...Samples.availability(), 'sessionDurationMinutes': 50, 'blockedDates': <Object>[]}))
    ..onPut(ApiEndpoints.trainerAvailability, respond: (_) => t.adapter.noContent()));

  Future<void> addOnSunday(WidgetTester tester, (String, String) start, (String, String) end) async {
    await tapAndSettle(tester, find.widgetWithText(TextButton, 'Add').at(1));
    await _pickTime(tester, start.$1, start.$2);
    await _pickTime(tester, end.$1, end.$2);
  }

  testWidgets('the week starts on Saturday', (tester) async {
    await _open(tester, AppRoutes.availability);
    double top(String day) => tester.getTopLeft(find.text(day)).dy;
    expect(top('Saturday'), lessThan(top('Sunday')));
    expect(top('Sunday'), lessThan(top('Friday')));
  });

  testWidgets('a new time is sent with the old ones; one that overlaps or ends early is refused with the reason', (tester) async {
    final app = await _open(tester, AppRoutes.availability);

    await addOnSunday(tester, ('11', '30'), ('11', '45'));
    expect(find.text('Slot overlaps another on the same day'), findsOneWidget, reason: 'Sunday has 10 to 12');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await addOnSunday(tester, ('9', '30'), ('9', '30'));
    expect(find.text('End time must be after start time'), findsOneWidget);
    // Right after one and right up to the next is not an overlap.
    await addOnSunday(tester, ('8', '00'), ('9', '05'));
    await addOnSunday(tester, ('9', '05'), ('10', '00'));
    await tapAndSettle(tester, find.text('Save Availability'));

    final sent = app.sent('PUT', ApiEndpoints.trainerAvailability).single!;
    final sunday = [for (final s in sent['weeklySlots'] as List) if ((s as Map)['dayOfWeek'] == 0) (s['startTime'], s['endTime'])];
    expect(sunday, [('10:00:00', '12:00:00'), ('08:00:00', '09:05:00'), ('09:05:00', '10:00:00')]);
    expect(sent['sessionDurationMinutes'], 45, reason: 'the nearest length the coach can pick');
    expect(app.at, AppRoutes.schedule);
  });

  testWidgets('with no hours left it says so instead of saving nothing', (tester) async {
    final app = await _open(tester, AppRoutes.availability);
    while (find.byIcon(Icons.close).evaluate().isNotEmpty) {
      await tapAndSettle(tester, find.byIcon(Icons.close).first);
    }
    expect(find.text('Not available'), findsNWidgets(7));
    await tapAndSettle(tester, find.text('Save'));
    expect(find.text('Add at least one slot before saving'), findsOneWidget);
    expect(app.sent('PUT', ApiEndpoints.trainerAvailability), isEmpty);
  });

  testWidgets('hours that did not load cannot be saved over', (tester) async {
    t = buildTestApiClient();
    var broken = true;
    t.adapter.onGet(ApiEndpoints.trainerAvailability,
        respond: (_) => broken ? t.adapter.error(500) : t.adapter.ok(Samples.availability()));
    await _open(tester, AppRoutes.availability);
    expect(find.text('Save'), findsNothing);
    expect(find.text('Not available'), findsNothing);

    broken = false;
    await tapAndSettle(tester, find.text('Retry'));
    expect(find.text('10:00 AM - 12:00 PM'), findsOneWidget);
  });
}

void _daysOffTests() {
  final first = DateUtils.addDaysToDate(_today, 3);
  final second = DateUtils.addDaysToDate(_today, 4);
  late List<String> off;
  late bool refused;

  setUp(() {
    off = [];
    refused = false;
    dynamic change(void Function() apply) {
      if (refused) return t.adapter.error(500);
      apply();
      return t.adapter.noContent();
    }

    t.adapter
      ..onGet(ApiEndpoints.trainerAvailability,
          respond: (_) => t.adapter.ok({
                ...Samples.availability(),
                'blockedDates': [for (final d in off) {'date': d}],
              }))
      ..onPost(ApiEndpoints.blockDate, respond: (r) => change(() => off.add(r.bodyAsMap!['date'] as String)))
      ..onPost(ApiEndpoints.unblockDate, respond: (r) => change(() => off.remove(r.bodyAsMap!['date'])));
  });

  String shown(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  for (final (page, add, remove) in [
    (AppRoutes.availability, 'Add leave', Icons.close),
    (AppRoutes.leaveManagement, 'Add Leave', Icons.delete_outline),
  ]) {
    testWidgets('are taken and given back from $page, and a refusal changes nothing', (tester) async {
      await _open(tester, page);
      await tapAndSettle(tester, find.text(add));
      await _pickDays(tester, first, second);
      expect(off, [apiDate(first), apiDate(second)]);
      expect(find.text(shown(first)), findsOneWidget);
      expect(find.text(shown(second)), findsOneWidget);

      refused = true;
      await tapAndSettle(tester, find.byIcon(remove).last);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text(shown(second)), findsOneWidget);

      refused = false;
      await tapAndSettle(tester, find.byIcon(remove).last);
      expect(off, [apiDate(first)]);
      expect(find.text(shown(second)), findsNothing);
    });
  }
}

Map<String, dynamic> _session(String id, DateTime day, String status) =>
    {...Samples.session(id: id, status: status), 'scheduledAt': day.add(const Duration(hours: 9)).toIso8601String()};

void _calendarTests() {
  testWidgets('each day shows its own sessions; one still to do opens live, one done opens the client', (tester) async {
    t.adapter
      ..onGet(ApiEndpoints.upcomingSessions, respond: (_) => t.adapter.ok([_session('today', _today, 'Confirmed')]))
      ..onGet(ApiEndpoints.sessions,
          respond: (r) => t.adapter.ok({'items': [if (r.q('status') == null) _session('done', _today, 'Completed')], 'totalCount': 1}));
    final app = await _open(tester, AppRoutes.schedule);
    expect(find.text('Mona Ali'), findsNWidgets(2));

    await tapAndSettle(tester, find.byIcon(Icons.play_circle_outline));
    expect(app.at, '/sessions/today/live');
    await app.back();
    await tapAndSettle(tester, find.text('Mona Ali').first);
    expect(app.at, '/clients/client-1');
    await app.back();

    // Another day of the week on screen.
    final other = _today.weekday == DateTime.saturday ? DateUtils.addDaysToDate(_today, 1) : DateUtils.addDaysToDate(_today, -1);
    await tapAndSettle(tester, find.text('${other.day}').first);
    expect(find.text('No sessions on this day'), findsOneWidget);
  });

  testWidgets('its buttons open the hours, the requests, weekly sessions and time off', (tester) async {
    final app = await _open(tester, AppRoutes.schedule);
    for (final (tip, address) in [('Availability', AppRoutes.availability), ('Booking Requests', AppRoutes.bookingRequests)]) {
      await tapAndSettle(tester, find.byTooltip(tip));
      expect(app.at, address);
      await app.back();
    }
    for (final (item, address) in [
      ('Recurring Sessions', AppRoutes.recurringSession),
      ('Leave Management', AppRoutes.leaveManagement),
    ]) {
      await tapAndSettle(tester, find.byType(PopupMenuButton<String>));
      await tapAndSettle(tester, find.text(item));
      expect(app.at, address);
      await app.back();
    }
  });

  testWidgets('a schedule that cannot load is never shown as an empty day', (tester) async {
    var broken = true;
    t.adapter.onGet(ApiEndpoints.upcomingSessions,
        respond: (_) => broken ? t.adapter.error(500) : t.adapter.ok([_session('today', _today, 'Confirmed')]));
    await _open(tester, AppRoutes.schedule);
    expect(find.text('No sessions'), findsNothing);

    broken = false;
    await tapAndSettle(tester, find.text('Retry'));
    expect(find.text('Mona Ali'), findsOneWidget);
  });
}

void _busyMonthTests() {
  testWidgets("a busy coach's latest sessions are on the calendar too, not only the month's first hundred", (tester) async {
    final early = DateUtils.addDaysToDate(_today, -20);
    final month = [
      for (var i = 0; i < 100; i++) _session('early-$i', early, 'Completed'),
      _session('today', _today, 'Completed'),
    ];
    t.adapter
      ..onGet(ApiEndpoints.upcomingSessions, respond: (_) => t.adapter.ok(<Object>[]))
      ..onGet(ApiEndpoints.sessions, respond: (r) {
        final skipped = (int.parse('${r.q('page')}') - 1) * int.parse('${r.q('pageSize')}');
        final items = r.q('status') == null ? month.skip(skipped).take(int.parse('${r.q('pageSize')}')).toList() : <Object>[];
        return t.adapter.ok({'items': items, 'totalCount': month.length});
      });

    await _open(tester, AppRoutes.schedule);

    expect(find.text('Mona Ali'), findsOneWidget);
  });
}
