import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/home/presentation/providers/home_providers.dart';
import 'package:gymapp_trainee/features/home/presentation/widgets/weekly_activity_chart.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';

import '../../phone/phone_harness.dart';
import '../../phone/session_fixtures.dart';

/// Friday 1 January 2027, the last day of the gym's week that started on Saturday 26 December.
final _friday = DateTime(2027, 1, 1, 12);

/// Shows the chart on [_friday] to a member with these sessions. His streak of days in a row is 0,
/// as the server says of anyone who did not train yesterday or today.
Future<void> _show(WidgetTester tester, List<SessionModel> sessions, {DateTime? now}) =>
    PhoneScene(Scaffold(body: WeeklyActivityChart(now: now ?? _friday)), textScale: 1, overrides: [
      mySessionsAllProvider.overrideWith((ref) async => sessions),
      progressDashboardProvider.overrideWith((ref) async => const ProgressDashboardModel()),
    ]).show(tester, Phone.iphone);

/// The days drawn as trained, 0 being Saturday.
List<int> _trainedDays(WidgetTester tester) => [
      for (final day in tester.widget<BarChart>(find.byType(BarChart)).data.barGroups)
        if (day.barRods.single.toY > 0.5) day.x,
    ];

void main() {
  testWidgets('three sessions this week are three days on the chart, days off in between or not', (tester) async {
    await _show(tester, [
      loggedSession('sat', DateTime(2026, 12, 26, 18)),
      loggedSession('mon', DateTime(2026, 12, 28, 18)),
      loggedSession('wed', DateTime(2026, 12, 30, 23, 30)),
    ]);

    expect(_trainedDays(tester), [0, 2, 4]);
    expect(find.text('س'), findsOneWidget, reason: 'the week opens on Saturday');
  });

  testWidgets('last week, a session to come and one the desk took back are not training this week', (tester) async {
    await _show(tester, [
      loggedSession('last friday', DateTime(2026, 12, 25, 18)),
      bookedSession('tonight', DateTime(2027, 1, 1, 20)),
      loggedSession('taken back', DateTime(2026, 12, 29, 18), confirmation: 'Reversed'),
    ]);

    expect(find.byType(BarChart), findsNothing);
    expect(find.text('مدربك هو اللي بيسجّل حصصك، ونتايجها هتظهر هنا.'), findsOneWidget);
  });

  testWidgets('on Saturday a new week opens, empty until the first session', (tester) async {
    final friday = loggedSession('fri', DateTime(2027, 1, 1, 18));
    final saturday = loggedSession('sat', DateTime(2027, 1, 2, 10));

    await _show(tester, [friday, saturday], now: DateTime(2027, 1, 2, 12));

    expect(_trainedDays(tester), [0]);
  });
}
