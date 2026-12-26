import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'journey_fixtures.dart';

final _now = DateTime(2026, 11, 13);

/// Day one at [from] kg, today at [to] kg, 34 days apart.
ProgressJourney _weights(double from, double to, {ProgressGoalType? goal = ProgressGoalType.loseFat, double? target}) =>
    journeyOf([weighIn('2026-10-10', from), weighIn('2026-11-10', to)], goal: goal, target: target);

/// A small phone with large text, or an ordinary one.
enum _Screen {
  phone(390, 1),
  smallLargeText(320, 1.6);

  final double width;
  final double textScale;
  const _Screen(this.width, this.textScale);
}

Future<void> _pump(WidgetTester tester, ProgressJourney journey, {bool arabic = true, _Screen on = _Screen.phone}) async {
  tester.view.physicalSize = Size(on.width, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(size: Size(on.width, 700), textScaler: TextScaler.linear(on.textScale)),
      child: Directionality(
        textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(body: SinceDayOneCard(journey: journey, isArabic: arabic, now: _now)),
      ),
    ),
  ));
}

IconTileTone _tone(WidgetTester tester) => tester.widget<IconTile>(find.byType(IconTile)).tone;

void main() {
  testWidgets('hidden until there is something to compare', (tester) async {
    await _pump(tester, journeyOf([weighIn('2026-11-10', 95)]));
    expect(find.byType(AppCard), findsNothing);
  });

  testWidgets('says from where, to where, and what is left of the way', (tester) async {
    await _pump(tester, _weights(92, 90, target: 86));

    expect(find.text('نزلت 2 كجم'), findsOneWidget);
    expect(find.text('من 92 لـ 90 كجم · بدأت من 34 يوم'), findsOneWidget);
    expect(find.text('قطعت 33٪ من الطريق'), findsOneWidget);
    expect(find.text('هدفك 86 كجم'), findsOneWidget);
    expect(_tone(tester), IconTileTone.good);
  });

  testWidgets('no target: the change stays, the bar goes', (tester) async {
    await _pump(tester, _weights(92, 90));

    expect(find.text('نزلت 2 كجم'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.textContaining('هدفك'), findsNothing);
  });

  testWidgets('weight that went the other way is told quietly, with what is left', (tester) async {
    await _pump(tester, _weights(90, 91, target: 86));

    expect(find.text('وزنك زاد 1 كجم'), findsOneWidget);
    expect(find.text('فاضل 5 كجم'), findsOneWidget);
    expect(_tone(tester), IconTileTone.quiet);
  });

  testWidgets('no goal: no praise and no blame', (tester) async {
    await _pump(tester, _weights(92, 90, goal: null));

    expect(find.text('وزنك نزل 2 كجم'), findsOneWidget);
    expect(_tone(tester), IconTileTone.quiet);
  });

  testWidgets('a muscle goal counts kilos up, and the end of the way is said as such', (tester) async {
    await _pump(tester, _weights(70, 75, goal: ProgressGoalType.buildMuscle, target: 75), arabic: false);

    expect(find.text('Up 5 kg'), findsOneWidget);
    expect(find.text('You reached your goal'), findsOneWidget);
  });

  testWidgets('almost there is not there yet', (tester) async {
    await _pump(tester, _weights(92, 86.02, target: 86));
    expect(find.text('قطعت 99٪ من الطريق'), findsOneWidget);
  });

  testWidgets('the same weight reads as steady', (tester) async {
    await _pump(tester, _weights(92, 92));

    expect(find.text('وزنك ثابت'), findsOneWidget);
    expect(find.text('92 كجم · بدأت من 34 يوم'), findsOneWidget);
  });

  testWidgets('measured by tape only: the first measurement leads, with no weight bar', (tester) async {
    await _pump(tester, journeyOf([
      entry('2026-10-10', {ProgressMetric.waist: 98}),
      entry('2026-11-10', {ProgressMetric.waist: 95}),
    ], goal: ProgressGoalType.loseFat, target: 86));

    expect(find.text('الوسط ↓ 3 سم'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    await _pump(tester, _weights(102.5, 98.4, target: 86.5), on: _Screen.smallLargeText);
    expect(tester.takeException(), isNull);
  });
}
