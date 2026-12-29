import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'journey_fixtures.dart';

final _now = DateTime(2026, 11, 13);

Future<void> pump(WidgetTester tester, Widget child, {bool arabic = false, double width = 432}) async {
  tester.view.physicalSize = Size(width * 2.5, 10000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    locale: Locale(arabic ? 'ar' : 'en'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ));
  await tester.pumpAndSettle();
}

/// Opens every check-in from the last line of the page.
Future<void> openCheckIns(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('check-ins')));
  await tester.pumpAndSettle();
}

/// Both arms, a little apart.
ProgressJourney _arms() => journeyOf([
      entry('2026-10-10', {ProgressMetric.leftArm: 34, ProgressMetric.rightArm: 34.5}),
      entry('2026-11-10', {ProgressMetric.leftArm: 38, ProgressMetric.rightArm: 38.6}),
    ]);

ProgressJourney threeCheckIns({ProgressGoalType? goal = ProgressGoalType.loseFat}) => journeyOf([
      entry('2026-10-10', {ProgressMetric.weight: 95, ProgressMetric.waist: 104}),
      weighIn('2026-10-25', 93, self: true),
      entry('2026-11-10', {ProgressMetric.weight: 91, ProgressMetric.waist: 99}),
    ], goal: goal, target: 85);

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
  });

  group('layout (EN, AR, small phone)', _layoutTests);
  group('chart', _chartTests);
  group('target and next check-in', _targetTests);
  group('interaction and states', _stateTests);
  group('coach view and goal picker', _extraTests);
  group('goal picker on a phone screen', _goalPickerPhoneTests);
  _goalAgainstTargetTests();
}

void _layoutTests() {
  testWidgets('member: the way to the target, chart, rest of the body and named coach check-ins', (tester) async {
    await pump(
      tester,
      ProgressJourneyView(
        journey: threeCheckIns(),
        isArabic: false,
        viewer: const MemberViewer(coachNames: {'coach-1': 'Ahmed'}),
        now: _now,
      ),
    );

    expect(find.text('Since day one · 34 days · Lose fat'), findsOneWidget);
    expect(find.text('Down 4 kg'), findsOneWidget, reason: 'the weight is said once');
    for (final point in ['95 kg', '91 kg', '85 kg']) {
      expect(find.text(point), findsOneWidget);
    }
    expect(find.text('104 → 99 cm'), findsOneWidget);
    expect(find.text('↓ 5 cm'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.text('Next check-in in 11 days'), findsOneWidget);

    await openCheckIns(tester);
    expect(find.text('Coach Ahmed'), findsNWidgets(2));
    expect(find.text('You'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('member in Arabic renders right-to-left without overflow', (tester) async {
    await pump(
      tester,
      ProgressJourneyView(journey: threeCheckIns(), isArabic: true, viewer: const MemberViewer(), now: _now),
      arabic: true,
    );

    expect(find.text('من اليوم الأول · 34 يوم · خسارة الدهون'), findsOneWidget);
    expect(find.text('نزلت 4 كجم'), findsOneWidget);
    expect(find.text('104 ← 99 سم'), findsOneWidget);
    final chart = tester.widget<LineChart>(find.byType(LineChart)).data.lineBarsData.single.spots;
    expect([for (final spot in chart) spot.y], [95, 93, 91], reason: 'losing weight goes down, as on every other chart');
    await openCheckIns(tester);
    expect(find.text('المدرب'), findsNWidgets(2));
    final dir = tester.widget<Directionality>(find.byType(Directionality).first);
    expect(dir.textDirection, TextDirection.rtl);
    expect(tester.takeException(), isNull);
  });

  testWidgets('small phone (320dp) in Arabic with every section has no overflow', (tester) async {
    final journey = journeyOf([
      entry('2026-08-01', {ProgressMetric.weight: 102.5, ProgressMetric.waist: 110.5, ProgressMetric.leftArm: 33.5}),
      entry('2026-11-10', {ProgressMetric.weight: 96.5, ProgressMetric.waist: 101.5, ProgressMetric.leftArm: 35.5}),
    ], goal: ProgressGoalType.buildMuscle, target: 90);
    await pump(
      tester,
      ProgressJourneyView(
        journey: journey,
        isArabic: true,
        viewer: const MemberViewer(coachNames: {'coach-1': 'عبد الرحمن'}),
        onEditGoal: () {},
        now: _now,
      ),
      arabic: true,
      width: 320,
    );

    expect(tester.takeException(), isNull);
    await openCheckIns(tester);
    expect(find.text('الكابتن عبد الرحمن'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}

void _chartTests() {
  testWidgets('the chart follows the metric chip, and has no period filter for a few check-ins', (tester) async {
    await pump(
      tester,
      ProgressJourneyView(journey: threeCheckIns(), isArabic: false, viewer: const MemberViewer(), now: _now),
    );
    expect(find.text('1M'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Waist'));
    await tester.pumpAndSettle();
    final waist = tester.widget<LineChart>(find.byType(LineChart)).data.lineBarsData.single.spots;
    expect([for (final spot in waist) spot.y], [104, 99]);
  });

  testWidgets('a long story can be narrowed to its last month', (tester) async {
    final journey = journeyOf([for (var month = 1; month <= 11; month++) weighIn('2026-${'$month'.padLeft(2, '0')}-10', 100.0 - month)]);
    await pump(tester, ProgressJourneyView(journey: journey, isArabic: false, viewer: const MemberViewer(), now: _now));
    int points() => tester.widget<LineChart>(find.byType(LineChart)).data.lineBarsData.single.spots.length;
    expect(points(), 11);
    await tester.tap(find.text('1M'));
    await tester.pumpAndSettle();
    expect(points(), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('two arms: the lower line has its numbers under it, and a screen reader hears both', (tester) async {
    await pump(tester, ProgressJourneyView(journey: _arms(), isArabic: false, viewer: const MemberViewer(), now: _now), width: 320);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Arms'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Left arm from 34 to 38 cm in 2 check-ins, Right arm from 34.5 to 38.6 cm in 2 check-ins'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void _targetTests() {
  testWidgets('two weeks after the last check-in it comes first, for the member and about the client', (tester) async {
    var logged = 0;
    Future<void> show(JourneyViewer viewer, {VoidCallback? onLog}) => pump(
          tester,
          ProgressJourneyView(
            journey: threeCheckIns(),
            isArabic: false,
            viewer: viewer,
            onRecordMeasurements: onLog,
            now: DateTime(2026, 11, 24),
          ),
        );
    await show(const MemberViewer(), onLog: () => logged++);
    await tester.tap(find.widgetWithText(FilledButton, 'Log'));
    expect(logged, 1);
    expect(find.text('All check-ins'), findsOneWidget);

    await show(const CoachViewer(coachId: 'coach-1'));
    expect(find.text('Check-in due for this client'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing, reason: 'the member logs it');
  });

  testWidgets('at the target the page says so', (tester) async {
    final journey = journeyOf([weighIn('2026-10-10', 95), weighIn('2026-11-10', 84)], goal: ProgressGoalType.loseFat, target: 85);
    await pump(tester, ProgressJourneyView(journey: journey, isArabic: false, viewer: const MemberViewer(), now: _now));
    expect(find.text('You reached your goal'), findsOneWidget);
  });

  testWidgets('a day one without weight still shows what it had', (tester) async {
    final journey = journeyOf([entry('2026-11-01', {ProgressMetric.waist: 98}), weighIn('2026-11-10', 90, self: true)]);
    await pump(tester, ProgressJourneyView(journey: journey, isArabic: false, viewer: const MemberViewer(), now: _now));
    expect(tester.takeException(), isNull);
    expect(find.text('98 cm'), findsOneWidget);
  });

  testWidgets('the coach reads about the client, whichever way the weight went', (tester) async {
    Future<void> show(List<double> kilos, {double? target}) => pump(
          tester,
          ProgressJourneyView(
            journey: journeyOf([weighIn('2026-10-10', kilos.first), weighIn('2026-11-10', kilos.last)],
                goal: ProgressGoalType.loseFat, target: target),
            isArabic: true,
            viewer: const CoachViewer(coachId: 'coach-1'),
            now: _now,
          ),
          arabic: true,
        );
    await show([90, 92]);
    expect(find.text('وزنه زاد 2 كجم'), findsOneWidget);
    await show([90, 84], target: 85);
    expect(find.text('نزل 6 كجم'), findsOneWidget);
    expect(find.text('وصل لهدفه'), findsOneWidget);
  });
}

void _stateTests() {
  testWidgets('single check-in shows the baseline message and nothing to compare', (tester) async {
    await pump(
      tester,
      ProgressJourneyView(
        journey: journeyOf([weighIn('2026-11-10', 95)]),
        isArabic: false,
        viewer: const MemberViewer(),
        now: _now,
      ),
    );

    expect(find.text('Your baseline is set'), findsOneWidget);
    expect(find.text('95 kg'), findsOneWidget);
    expect(find.byKey(const Key('body-changes')), findsNothing);
    await openCheckIns(tester);
    expect(find.text('Day 1'), findsOneWidget, reason: 'timeline badge');
  });

  testWidgets('first check-in: the member reads about themselves, the coach about the client', (tester) async {
    Future<void> show(JourneyViewer viewer) => pump(
          tester,
          ProgressJourneyView(
            journey: journeyOf([weighIn('2026-11-10', 95, self: true)]),
            isArabic: true,
            viewer: viewer,
            onEditGoal: () {},
            now: _now,
          ),
          arabic: true,
        );

    await show(const MemberViewer());
    expect(find.text('حدد هدفك'), findsOneWidget);
    expect(find.text('البداية من قياس سجّلته بنفسك'), findsOneWidget);

    await show(const CoachViewer(coachId: 'coach-1'));
    expect(find.text('حدد الهدف'), findsOneWidget);
    expect(find.text('البداية من قياس سجّله العميل بنفسه'), findsOneWidget);
    expect(find.textContaining(RegExp('هدفك|تقدمك|بنفسك')), findsNothing);
  });

  testWidgets('no goal + edit callback shows "Set a goal" and calls back', (tester) async {
    var tapped = false;
    await pump(
      tester,
      ProgressJourneyView(
        journey: threeCheckIns(goal: null),
        isArabic: false,
        viewer: const MemberViewer(),
        onEditGoal: () => tapped = true,
        now: _now,
      ),
    );

    await tester.tap(find.text('Set a goal'));
    expect(tapped, isTrue);
  });

  testWidgets('empty: member is told the coach measures in the first session', (tester) async {
    await pump(tester, ProgressJourneyView(journey: journeyOf([]), isArabic: false, viewer: const MemberViewer()));

    expect(find.textContaining('first measurements in your first session'), findsOneWidget);
    expect(find.text('Record measurements'), findsNothing);
  });
}

void _extraTests() {
  testWidgets('empty: coach gets a record-measurements action; own entries show as You', (tester) async {
    var recorded = false;
    await pump(
      tester,
      ProgressJourneyView(
        journey: journeyOf([]),
        isArabic: false,
        viewer: const CoachViewer(coachId: 'coach-1'),
        onRecordMeasurements: () => recorded = true,
      ),
    );
    await tester.tap(find.text('Record measurements'));
    expect(recorded, isTrue);

    await pump(
      tester,
      ProgressJourneyView(journey: threeCheckIns(), isArabic: false, viewer: const CoachViewer(coachId: 'coach-1'), now: _now),
    );
    await openCheckIns(tester);
    expect(find.text('You'), findsNWidgets(2));
    expect(find.text('Client'), findsOneWidget);
  });

  testWidgets('goal picker returns the goal and target, and rejects an impossible target', (tester) async {
    GoalSelection? picked;
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              picked = await showGoalPicker(context, strings: const ProgressJourneyStrings(false)),
          child: const Text('open'),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Build muscle'));
    // "2" is what a member types when they mean "lose 2 kg": not a body weight.
    for (final typo in ['0', '2', '400']) {
      await tester.enterText(find.byType(TextField), typo);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter the target weight, 30 to 250 kg'), findsOneWidget);
      expect(picked, isNull);
    }

    await tester.enterText(find.byType(TextField), '78,5');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(picked?.goal, ProgressGoalType.buildMuscle);
    expect(picked?.targetWeight, 78.5);
  });
}

void _goalAgainstTargetTests() {
  testWidgets('"lose fat, 95 kg" for someone who weighs 88 is asked about once, then taken as meant', (tester) async {
    GoalSelection? picked;
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => picked =
              await showGoalPicker(context, strings: const ProgressJourneyStrings(true), now: const GoalNow(weight: 88)),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(const ProgressJourneyStrings(true).goal(ProgressGoalType.loseFat)));
    await tester.enterText(find.byType(TextField), '95');

    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('الوزن دلوقتي 88 كجم'), findsOneWidget);
    expect(picked, isNull);

    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(picked?.targetWeight, 95);
  });
}

void _goalPickerPhoneTests() {
  testWidgets('coach goal picker with an occasion keeps Save on a phone screen and saves the roadmap', (tester) async {
    // A phone-sized screen: before the fix the coach's roadmap fields pushed Save off the bottom.
    tester.view.physicalSize = const Size(390 * 2.5, 700 * 2.5);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    GoalSelection? picked;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => picked = await showGoalPicker(
              context,
              strings: const ProgressJourneyStrings(false),
              now: GoalNow(
                goal: ProgressGoalModel(
                  goal: ProgressGoalType.loseFat,
                  targetWeight: 80,
                  eventType: GoalEventType.wedding,
                  eventDate: DateTime.now().add(const Duration(days: 60)),
                ),
              ),
              roadmap: GoalRoadmapMode.coach,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('goal_event_label')), findsOneWidget);

    final save = find.byKey(const Key('goal_picker_save'));
    expect(tester.getRect(save).bottom, lessThanOrEqualTo(700));

    await tester.ensureVisible(find.byKey(const Key('goal_event_label')));
    await tester.enterText(find.byKey(const Key('goal_event_label')), "My sister's wedding");
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(picked?.goal, ProgressGoalType.loseFat);
    expect(picked?.roadmap?.eventType, GoalEventType.wedding);
    expect(picked?.roadmap?.eventLabel, "My sister's wedding");
  });
}
