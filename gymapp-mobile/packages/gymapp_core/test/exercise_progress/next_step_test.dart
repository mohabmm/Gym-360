import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'board_fixtures.dart';

ExerciseEntryModel _entry(String id, {double? weight, int reps = 24, int? seconds}) => ExerciseEntryModel(
      sessionId: id,
      date: DateTime(2026, 11, 1),
      sessionNumber: 1,
      sets: 3,
      reps: '8',
      totalReps: reps,
      weight: weight,
      measure: seconds == null ? ExerciseMeasure.reps : ExerciseMeasure.time,
      bestSeconds: seconds,
    );

ExerciseHistoryModel _history(List<ExerciseEntryModel> entries) =>
    ExerciseHistoryModel(key: 'k', name: 'k', entries: entries, trend: const ExerciseTrendModel());

/// The board after its last session was changed to carry [target] and [focus].
ExerciseProgressModel _boardWith({Map<String, dynamic>? target, String? focus}) => ExerciseProgressModel.fromJson({
      'exercises': [
        {
          'key': 'bench',
          'name': 'Bench',
          'trend': const {},
          'entries': [{'sessionId': 's1', 'date': '2026-11-01', 'sessionNumber': 1, 'sets': 3, 'reps': '8', 'target': target}],
        },
      ],
      'sessions': [
        {'sessionId': 's1', 'sessionNumber': 1, 'date': '2026-11-01', 'exerciseKeys': ['bench'], 'coachRecap': {'nextSessionFocus': focus}},
      ],
    });

void main() {
  test('the change is from the last time, not the first time', () {
    final last = _entry('3', weight: 70);
    final history = _history([_entry('1', weight: 50), _entry('2', weight: 65), last]);

    expect(ExerciseDelta.forEntry(history, last).kg, 5);
  });

  test('an exercise that turned from reps to a hold is compared with the last hold', () {
    final last = _entry('3', seconds: 60);

    expect(ExerciseDelta.forEntry(_history([_entry('1', seconds: 45), _entry('2', weight: 10), last]), last).seconds, 15);
    expect(ExerciseDelta.forEntry(_history([_entry('2', weight: 10), last]), last).isFirstTime, isTrue);
  });

  test('a first weight on a bodyweight exercise is not called "+20 kg"', () {
    final delta = ExerciseDelta.between(_entry('1', reps: 24), _entry('2', weight: 20, reps: 30));

    expect((delta.kg, delta.reps), (null, 6));
  });

  test('same as last time is neither up nor down', () {
    final same = ExerciseDelta.between(_entry('1', weight: 60), _entry('2', weight: 60));

    expect((same.isUp, same.isDown, same.isSame), (false, false, true));
    expect((ExerciseDelta.firstTime.isUp, ExerciseDelta.firstTime.isDown), (false, false));
  });

  test('a session has wins when anything went up, and none when nothing did', () {
    final board = trialBoard();

    expect(SessionRecap.of(board, board.sessions.last).hasWins, isTrue);
    expect(SessionRecap.of(board, board.sessions[1]).hasWins, isFalse, reason: 'first row session: nothing to beat');
  });

  test('next time shows with targets alone or a focus alone, and not when the coach set nothing', () {
    expect(NextSessionPlan.of(_boardWith(target: {'weight': 65}))?.targets, hasLength(1));
    expect(NextSessionPlan.of(_boardWith(focus: 'ثبت ضهرك'))?.focus, 'ثبت ضهرك');
    expect(NextSessionPlan.of(_boardWith()), isNull);
    expect(NextSessionPlan.of(_boardWith(target: {'reps': ' '})), isNull, reason: 'an empty target is no target');
  });

  test('free sessions are left only on a trial that is not used up', () {
    bool left(int used, {bool trial = true}) =>
        ExerciseProgressSummaryModel(trialSessionsUsed: used, trialSessionsTotal: 2, isTrialView: trial).hasFreeSessionsLeft;

    expect([left(1), left(2), left(1, trial: false)], [true, false, false]);
  });
}
