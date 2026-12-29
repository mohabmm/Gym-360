import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/progress/presentation/widgets/overview_totals.dart';

import 'exercise_progress_fixtures.dart';

/// One session, as coach Bassem logged it for a new member: four lifts and a weighted plank.
ExerciseProgressModel _firstSessionBoard() {
  Map<String, dynamic> set(int? reps, num weight, {int? seconds}) => {'reps': reps, 'weight': weight, 'seconds': seconds};
  Map<String, dynamic> lift(String name, List<Map<String, dynamic>> sets, {int measure = 0}) {
    final weighted = sets.where((s) => s['reps'] != null);
    final volume = weighted.isEmpty ? null : weighted.fold<num>(0, (sum, s) => sum + (s['reps'] as int) * (s['weight'] as num));
    return {
      'key': name.toLowerCase(),
      'name': name,
      'entries': [
        {
          'sessionId': 's1',
          'date': '2026-12-09',
          'sessionNumber': 1,
          'dayLabel': 'Day A – Full body',
          'sets': sets.length,
          'reps': '10',
          'weight': sets.map((s) => s['weight'] as num).reduce((a, b) => a > b ? a : b),
          'volume': volume,
          'measure': measure,
          'setEntries': sets,
          'isPersonalBest': false,
        }
      ],
      'trend': <String, dynamic>{},
    };
  }

  final exercises = [
    lift('Goblet Squat', [set(10, 8), set(10, 8), set(10, 8)]),
    lift('Machine Chest Press', [set(10, 25), set(10, 25), set(10, 20)]),
    lift('Lat Pulldown', [set(10, 25), set(10, 25), set(10, 20)]),
    lift('Dumbbell Shoulder Press', [set(10, 10), set(10, 10), set(10, 6)]),
    lift('Plank', [set(null, 15, seconds: 30), set(null, 15, seconds: 30), set(null, 16, seconds: 30)], measure: 1),
  ];
  return ExerciseProgressModel.fromJson({
    'summary': {'sessionsLogged': 1, 'firstSessionDate': '2026-12-09', 'lastSessionDate': '2026-12-09'},
    'exercises': exercises,
  });
}

BodyMetricEntryModel _weighIn(String date, double kg) => BodyMetricEntryModel(
      id: date,
      userId: 'm1',
      gymId: 'g1',
      date: date,
      weight: kg,
      weightUnit: 'Kg',
      source: 'TrainerMeasured',
      loggedBy: 'c1',
      createdAt: DateTime.parse(date),
    );

ProgressJourney _journey(List<BodyMetricEntryModel> entries, {double target = 82}) => ProgressJourney.from(ProgressJourneyModel(
      userId: 'm1',
      entries: entries,
      goal: ProgressGoalModel(goal: ProgressGoalType.loseFat, targetWeight: target),
    ));

Future<void> _pump(WidgetTester tester, Widget child, {String locale = 'en'}) async {
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    locale: Locale(locale),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(body: ColoredBox(color: Colors.black, child: child)),
  ));
  await tester.pumpAndSettle();
}

String _text(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(Key(key))).data!;

void _firstSessionsTests() {
  testWidgets('first session: kg moved is reps × kg (timed plank left out), bests wait for session 2', (tester) async {
    await _pump(tester, OverviewTotals(board: _firstSessionBoard()));

    // 240 + 700 + 700 + 260 — shown in kilograms, never as "1.9 tonnes".
    expect(_text(tester, 'overview_kg_moved'), '1,900 kg');
    expect(find.text('Weight lifted (reps × kg)'), findsOneWidget);
    expect(_text(tester, 'overview_records'), '—');
    expect(find.text('Personal bests — from session 2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('overview_kg_moved')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('lifted_breakdown')), findsOneWidget);
    for (final line in ['240 kg', '700 kg', '260 kg']) {
      expect(find.text(line), findsWidgets);
    }
    expect(find.text('Session 1 · 10×25 · 10×25 · 10×20 kg'), findsNWidgets(2));
    expect(find.text('timed — not counted'), findsOneWidget);
    expect(_text(tester, 'lifted_breakdown_total'), '1,900 kg');
  });

  // The board lists by exercise: the bench of sessions 1 and 3, then the row of session 2.
  test('what was lifted reads session by session, the first one on top', () {
    final sessions = [for (final line in LiftedLine.of(trialBoard())) line.entry.sessionNumber];

    expect(sessions.toSet().length, greaterThan(1));
    expect(sessions, [...sessions]..sort());
  });

  testWidgets('the word under the number of sessions agrees with it', (tester) async {
    for (final (attended, word) in const [(1, 'حصة'), (5, 'حصص'), (12, 'حصة')]) {
      await _pump(tester, OverviewTotals(board: _firstSessionBoard(), attendedSessions: attended), locale: 'ar');

      expect(find.text(word), findsOneWidget, reason: '$attended');
    }
  });

  testWidgets('after an exercise is repeated the personal-best count shows', (tester) async {
    await _pump(tester, OverviewTotals(board: trialBoard()));

    expect(_text(tester, 'overview_kg_moved'), '4,935 kg');
    expect(_text(tester, 'overview_records'), '1');
    expect(find.text('Personal bests'), findsOneWidget);
  });
}

void _weightGoalTests() {
  testWidgets('one weigh-in: the goal shows its target, no 0% ring', (tester) async {
    await _pump(tester, OverviewGoalBadge(journey: _journey([_weighIn('2026-12-09', 87)])));

    expect(find.byKey(const Key('overview_goal_target')), findsOneWidget);
    expect(find.byKey(const Key('overview_goal_ring')), findsNothing);
    expect(find.text('82 kg'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('a saved target that is no body weight (a "2 kg" typo) is not shown as the goal', (tester) async {
    await _pump(tester, OverviewGoalBadge(journey: _journey([_weighIn('2026-12-09', 87)], target: 2)));

    expect(find.byKey(const Key('overview_goal_target')), findsNothing);
    expect(find.byKey(const Key('overview_goal_ring')), findsNothing);
    expect(find.text('2 kg'), findsNothing);
  });

  testWidgets('second weigh-in: the ring says how far toward the target weight', (tester) async {
    await _pump(tester, OverviewGoalBadge(journey: _journey([_weighIn('2026-12-09', 87), _weighIn('2026-12-23', 85)])));

    expect(find.byKey(const Key('overview_goal_ring')), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);
    expect(find.text('of the way to 82 kg'), findsOneWidget);
  });

  testWidgets('the ring never says 100% before the goal is reached, as home does', (tester) async {
    await _pump(tester, OverviewGoalBadge(journey: _journey([_weighIn('2026-12-09', 95), _weighIn('2026-12-23', 82.05)])));

    expect(find.text('99%'), findsOneWidget);
  });
}

void main() {
  test('"day N with your coach" moves on at midnight, also after the clocks went forward', () {
    final first = DateTime(2026, 4, 1);

    expect(dayWithCoach(first, DateTime(2026, 4, 1, 20)), 1);
    expect(dayWithCoach(first, DateTime(2026, 4, 30, 0, 30)), 30);
    expect(dayWithCoach(null, DateTime(2026, 4, 1)), isNull);
  });

  _firstSessionsTests();
  _weightGoalTests();
}
