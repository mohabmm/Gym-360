import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'board_fixtures.dart';
import 'exercise_progress_view_test.dart' show pump;

/// Tuesday after the fixture's last session (Sun 8 Nov).
final _now = DateTime(2026, 11, 10);

ExerciseProgressView _view({
  ExerciseProgressModel? board,
  bool arabic = false,
  ValueChanged<String>? onOpen,
  ProgressAudience audience = ProgressAudience.member,
  DateTime? now,
}) =>
    ExerciseProgressView(
      board: board ?? trialBoard(),
      goal: ProgressGoalType.buildMuscle,
      isArabic: arabic,
      audience: audience,
      onOpenSession: onOpen,
      now: now ?? _now,
    );

/// Words that talk to the member ("your goal", "your session", "you hit").
final _toMember = RegExp('هدفك|قوتك|تقدمك|أصبحت|حصتك|حصصك|مدربك|حققت|رفعتها');

ExerciseProgressModel _withMuscles() => ExerciseProgressModel.fromJson(_withMusclesJson());

Map<String, dynamic> _withMusclesJson() {
  final json = trialBoardJson();
  final exercises = json['exercises'] as List;
  (exercises[0] as Map)['muscleGroups'] = ['Chest', 'Triceps'];
  (exercises[1] as Map)['muscleGroups'] = ['Back'];
  return json;
}

void main() {
  _monthTests();
  _audienceAndTabTests();
}

/// Hero, heatmap, records, feed and the recap page.
void _monthTests() {
  testWidgets('hero: the month in numbers, streak, cars line and month switch limits', (tester) async {
    await pump(tester, _view());

    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Sessions with exercises'), findsOneWidget);
    expect(find.text('▲ 3 vs October'), findsOneWidget);
    expect(find.textContaining('4,935'), findsOneWidget);
    expect(find.text("That's 3 cars lifted this month!"), findsOneWidget);
    expect(find.text('Best ever: 2 weeks'), findsOneWidget);
    // First and current month: both arrows off.
    final arrows = tester.widgetList<IconButton>(find.byType(IconButton)).where((b) => b.tooltip?.contains('month') ?? false);
    expect(arrows.every((b) => b.onPressed == null), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('heatmap, records wall and goal story', (tester) async {
    await pump(tester, _view());

    expect(find.text('Consistency'), findsOneWidget);
    expect(find.text('3 training days'), findsOneWidget);
    expect(find.text('1 new personal record'), findsOneWidget);
    expect(find.text('62.5 kg'), findsOneWidget);
    expect(find.text('▲ 2.5 kg'), findsOneWidget);
    expect(find.text('Stronger on 1 of 1 exercises'), findsOneWidget);
    expect(find.text('Muscle balance'), findsNothing);
  });

  testWidgets('sessions feed by week: volume vs last same day, top set, record and coach effort', (tester) async {
    String? opened;
    await pump(tester, _view(onOpen: (id) => opened = id, now: DateTime(2026, 11, 20)));

    expect(find.text('Your next session'), findsOneWidget);
    expect(find.text('Last week'), findsOneWidget);
    expect(find.text('2 sessions'), findsOneWidget);
    expect(find.text('Oct 31 – Nov 6'), findsOneWidget);
    expect(find.text('Sun, Nov 8 · Session 3 · Trial'), findsOneWidget);
    expect(find.text('▲ 20% vs last Push Day'), findsOneWidget);
    expect(find.text('62.5 × 10'), findsOneWidget);
    expect(find.text('NEW PR'), findsOneWidget);
    expect(tester.widget<EffortDots>(find.byType(EffortDots)).rating, 4);

    await tester.tap(find.text('Sun, Nov 8 · Session 3 · Trial'));
    expect(opened, 's3');
  });

  testWidgets('without a handler a card opens the session recap page', (tester) async {
    await pump(tester, _view());

    await tester.tap(find.text('Sun, Nov 8 · Session 3 · Trial'));
    await tester.pumpAndSettle();

    expect(find.text('Session details'), findsOneWidget);
    expect(find.text('NEW PERSONAL RECORD'), findsOneWidget);
    expect(find.text('Bench press 62.5 kg'), findsOneWidget);
    expect(find.text('Previous best: 60 kg'), findsOneWidget);
    expect(find.text('“Great energy today”'), findsOneWidget);
    expect(find.text('NEXT SESSION FOCUS'), findsOneWidget);
    expect(find.text('Add 2.5 kg on bench'), findsOneWidget);
    expect(find.text('+2.5 kg'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// Muscle balance wording per audience, tabs, trial, empty and Arabic.
void _audienceAndTabTests() {
  testWidgets('muscle balance shows once exercises carry muscle groups, with a nudge for the lagging one', (tester) async {
    await pump(tester, _view(board: _withMuscles()));

    expect(find.text('Muscle balance'), findsOneWidget);
    expect(find.text('Chest'), findsWidgets);
    expect(find.text('Legs is falling behind. Ask your coach to add it next session.'), findsOneWidget);
  });

  testWidgets('coach audience speaks about the client', (tester) async {
    await pump(tester, _view(board: _withMuscles(), audience: ProgressAudience.coach));

    expect(find.text('Your client lifted 3 cars worth this month'), findsOneWidget);
    expect(find.text("Legs is falling behind — add it to your client's next session."), findsOneWidget);
    expect(find.text("Client's goal: build muscle, we follow the working weight"), findsOneWidget);
  });

  testWidgets('the goal story in Arabic says whose goal it is: yours to the member, the client\'s to the coach', (tester) async {
    await pump(tester, _view(arabic: true));
    expect(find.text('هدفك بناء العضلات: نتابع وزن التمرين'), findsOneWidget);

    await pump(tester, _view(arabic: true, audience: ProgressAudience.coach));
    expect(find.text('هدف العميل بناء العضلات: نتابع وزن التمرين'), findsOneWidget);
    expect(find.textContaining('هدفك'), findsNothing);
  });

  testWidgets('trial used up, sessions and exercises: nothing on the coach board is said to the member', (tester) async {
    final json = _withMusclesJson();
    (json['summary'] as Map)
      ..['trialSessionsUsed'] = 3
      ..['trialSessionsTotal'] = 3;
    await pump(
      tester,
      _view(arabic: true, audience: ProgressAudience.coach, board: ExerciseProgressModel.fromJson(json)),
      arabic: true,
    );

    expect(find.text('انتهت الحصص المجانية'), findsOneWidget);
    expect(find.text('الحصة القادمة للعميل'), findsOneWidget);
    expect(find.textContaining(_toMember), findsNothing);
    await tester.tap(find.text('التمارين'));
    await tester.pumpAndSettle();
    expect(find.textContaining(_toMember), findsNothing);
  });

  test('every coach line of the board speaks about the client', () {
    const coach = CoachBoardStrings(true);
    final lines = [
      coach.targetHit,
      coach.nextSession,
      coach.targetsSet(2),
      for (final goal in [...ProgressGoalType.values, null]) coach.goalFocus(goal),
      for (final goal in ProgressGoalType.values) coach.headline(BoardInsight.of(trialBoard(), goal)),
      coach.targetsHit(3),
    ];
    for (final line in lines) {
      expect(line, isNot(matches(_toMember)));
    }
  });

  testWidgets('switching to exercises shows the per-exercise board', (tester) async {
    await pump(tester, _view());

    await tester.tap(find.text('Exercises'));
    await tester.pumpAndSettle();

    expect(find.text('Push Day · 2'), findsOneWidget);
    expect(find.text('vs last time: +2.5 kg'), findsOneWidget);
    expect(find.text('Your next session'), findsNothing);
  });

  testWidgets('short trial shows one dot per free session', (tester) async {
    final json = trialBoardJson();
    (json['summary'] as Map)['trialSessionsTotal'] = 4;
    await pump(tester, _view(board: ExerciseProgressModel.fromJson(json)));

    expect(find.text('1 free session left'), findsOneWidget);
    expect(find.text('Free session 4 of 4'), findsOneWidget);
  });

  testWidgets('a custom empty widget replaces the default message', (tester) async {
    await pump(
      tester,
      ExerciseProgressView(board: ExerciseProgressModel.fromJson(const {}), goal: null, isArabic: false, empty: const Text('first session soon')),
    );

    expect(find.text('first session soon'), findsOneWidget);
    expect(find.text('No numbers yet'), findsNothing);
  });

  testWidgets('Arabic: right-to-left, Arabic month and week start', (tester) async {
    await pump(tester, _view(arabic: true), arabic: true);

    expect(find.text('نوفمبر 2026'), findsOneWidget);
    expect(find.text('الحصص'), findsOneWidget);
    expect(find.text('سبت'), findsOneWidget);
    expect(find.text('▲ 20% عن آخر يوم الدفع'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('نوفمبر 2026'))), TextDirection.rtl);
    expect(tester.takeException(), isNull);
  });
}
