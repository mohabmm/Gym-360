import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../progress_journey/journey_fixtures.dart';

/// Egypt moves its clocks: 24 April 2026 is one hour short, 29 October 2026 one hour long.
/// Days and weeks counted across those nights must still be whole ones. CI runs this package on
/// Egypt's clock (`TZ` in mobile-checks.yml); on a machine set to another zone these pass anyway.
ExerciseProgressModel _sessionsOn(List<String> dates) => ExerciseProgressModel.fromJson({
      'summary': {'sessionsLogged': dates.length, 'hasPaidPackage': true, 'isTrialView': false},
      'exercises': const [],
      'sessions': [
        for (final (i, date) in dates.indexed) {'sessionId': 's$i', 'sessionNumber': i + 1, 'date': date, 'exerciseKeys': const []},
      ],
    });

void main() {
  test('a member who started before the summer clock is not a day behind all summer', () {
    final journey = journeyOf([weighIn('2026-03-01', 90)]);

    expect(journey.daysSinceStart(DateTime(2026, 5, 1)), 61);
    expect(journey.daysSinceStart(DateTime(2026, 11, 1)), 245);
  });

  test('an event 8 days away across the clock change is in its second week', () {
    expect(GoalRoadmap.weeksUntil(DateTime(2026, 4, 28), DateTime(2026, 4, 20)), 2);
  });

  test("the plan's week starts at the first minute of Saturday", () {
    expect(PlanWeekStatsModel.weekStart(DateTime(2026, 10, 30)), DateTime(2026, 10, 24));
  });

  testWidgets('sessions of one gym week stay under one heading, and last week keeps its name', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: SessionFeed(
            board: _sessionsOn(['2026-10-25', '2026-10-30']),
            month: const ProgressMonth(2026, 10),
            strings: const ExerciseProgressStrings(true),
            onOpenSession: (_) {},
            now: DateTime(2026, 11, 1),
          ),
        ),
      ),
    ));

    expect(find.text('الأسبوع اللي فات'), findsOneWidget);
    expect(find.text('حصتين'), findsOneWidget);
  });
}
