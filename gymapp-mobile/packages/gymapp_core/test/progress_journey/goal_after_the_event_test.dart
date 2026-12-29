import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

DateTime _inDays(int days) => DateUtils.dateOnly(DateTime.now()).add(Duration(days: days, hours: 2));

/// The coach's goal sheet for a client with a wedding [days] from today.
Future<List<GoalSelection?>> _open(WidgetTester tester, {required int days}) async {
  tester.view.physicalSize = const Size(1000, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final chosen = <GoalSelection?>[];
  final current = ProgressGoalModel(
    goal: ProgressGoalType.loseFat,
    targetWeight: 80,
    eventType: GoalEventType.wedding,
    eventDate: _inDays(days),
    eventLabel: 'the wedding',
    expectedMinKg: 4,
    expectedMaxKg: 6,
  );
  await tester.pumpWidget(MaterialApp(
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () async => chosen.add(await showGoalPicker(
            context,
            strings: const ProgressJourneyStrings(false),
            now: GoalNow(goal: current),
            roadmap: GoalRoadmapMode.coach,
          )),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return chosen;
}

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

void main() {
  // The server takes only a day still to come: every save after the wedding was refused.
  for (final days in [0, -3]) {
    testWidgets('a goal can be saved again when its event was ${-days} days ago', (tester) async {
      final chosen = await _open(tester, days: days);
      await tester.enterText(find.byType(TextField).first, '78');
      await _tap(tester, 'goal_picker_save');

      expect(chosen.single!.targetWeight, 78);
      expect(chosen.single!.roadmap!.toJson().values, everyElement(isNull));
    });
  }

  testWidgets('after the event a new one gets a new date from the calendar', (tester) async {
    final chosen = await _open(tester, days: -3);
    await _tap(tester, 'goal_event_Summer');
    await _tap(tester, 'goal_event_date');
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await _tap(tester, 'goal_picker_save');

    final roadmap = chosen.single!.roadmap!;
    expect(roadmap.eventType, GoalEventType.summer);
    expect(roadmap.eventDate!.isAfter(DateTime.now()), isTrue);
  });

  testWidgets('an event still to come stays as it was, and its range can be typed in Arabic digits', (tester) async {
    final chosen = await _open(tester, days: 40);
    await tester.enterText(find.byKey(const Key('goal_expected_min')), '٥');
    await tester.enterText(find.byKey(const Key('goal_expected_max')), '٧٫٥');
    await _tap(tester, 'goal_picker_save');

    final roadmap = chosen.single!.roadmap!;
    expect((roadmap.eventType, roadmap.eventLabel), (GoalEventType.wedding, 'the wedding'));
    expect(DateUtils.isSameDay(roadmap.eventDate, _inDays(40)), isTrue);
    expect((roadmap.expectedMinKg, roadmap.expectedMaxKg), (5, 7.5));
  });
}
