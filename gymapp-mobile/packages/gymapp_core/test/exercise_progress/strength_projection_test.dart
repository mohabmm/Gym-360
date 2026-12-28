import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// One weighted exercise logged on [weights] (one session a week, from 2 Nov 2026).
ExerciseProgressModel _board(List<num> weights, {String key = 'squat'}) => ExerciseProgressModel.fromJson({
      'summary': {'sessionsLogged': weights.length},
      'days': const [],
      'sessions': const [],
      'exercises': [
        {
          'key': key,
          'name': key,
          'entries': [
            for (var i = 0; i < weights.length; i++)
              {
                'sessionId': 's$i',
                'date': DateTime(2026, 11, 2).add(Duration(days: 7 * i)).toIso8601String(),
                'sessionNumber': i + 1,
                'sets': 3,
                'reps': '8',
                'totalReps': 24,
                'weight': weights[i],
                'volume': weights[i] * 24,
              },
          ],
          'trend': const {},
        },
      ],
    });

void main() {
  // Last trained on 16 November: eight weeks on is 11 January.
  test('a member back after a long break is not promised a weight for a month already gone', () {
    final board = _board([60, 62.5, 65]);
    expect(StrengthProjection.of(board, now: DateTime(2027, 1, 11, 20)), isNotNull);
    expect(StrengthProjection.of(board, now: DateTime(2027, 1, 12)), isNull);
  });

  test('the day is eight weeks on, also when the clocks change in between', () {
    final json = _boardJson('squat', [60, 62.5, 65]);
    // The clocks go back on 30 October.
    for (final (i, day) in const ['2026-10-03', '2026-10-10', '2026-10-17'].indexed) {
      ((json['entries'] as List)[i] as Map)['date'] = day;
    }
    expect(StrengthProjection.of(ExerciseProgressModel.fromJson({'exercises': [json]}))!.targetDate, DateTime(2026, 12, 12));
  });

  test('fewer than 3 sessions: no estimate', () {
    expect(StrengthProjection.of(_board([60, 65])), isNull);
  });

  test('flat or falling: no estimate', () {
    expect(StrengthProjection.of(_board([60, 60, 60])), isNull);
    expect(StrengthProjection.of(_board([70, 65, 60])), isNull);
  });

  test('rising: the line carried 8 weeks ahead, rounded down to 2.5 kg', () {
    final p = StrengthProjection.of(_board([60, 62.5, 65]))!;
    // +2.5 kg a week → 65 + 8 × 2.5 = 85, capped at 65 × 1.25 = 81.25 → 80.
    expect(p.targetKg, 80);
    expect(p.targetDate, DateTime(2026, 11, 16).add(const Duration(days: 56)));
    expect(p.actual, hasLength(3));
    expect(p.bestKg, 65);
  });

  test('a slow climb is not capped', () {
    final p = StrengthProjection.of(_board([100, 100.5, 101]))!;
    // +0.5 kg a week → 101 + 4 = 105.
    expect(p.targetKg, 105);
  });

  test('picks the most-trained weighted exercise, not a timed one done more often', () {
    final bench = _boardJson('bench', [40, 42.5]);
    final squat = _boardJson('squat', [60, 62.5, 65]);
    final plank = _boardJson('plank', [null, null, null, null]);

    final p = StrengthProjection.of(ExerciseProgressModel.fromJson({'exercises': [bench, squat, plank]}))!;

    expect(p.exercise.key, 'squat');
  });

  test('two exercises trained as often: the one listed first', () {
    final both = {'exercises': [_boardJson('bench', [40, 42.5, 45]), _boardJson('squat', [60, 62.5, 65])]};
    expect(StrengthProjection.of(ExerciseProgressModel.fromJson(both))!.exercise.key, 'bench');
  });

  test('a climb with a dip in it follows the whole line, not the last jump', () {
    // Least squares over 60, 50, 70: +5 kg a week, 65 on the last day → 105, capped at 70 × 1.25 = 87.5.
    expect(StrengthProjection.of(_board([60, 50, 70]))!.targetKg, 87.5);
    // 100, 104, 102: +1 kg a week, 103 on the last day → 111 → 110.
    final p = StrengthProjection.of(_board([100, 104, 102]))!;
    expect((p.targetKg, p.bestKg), (110, 104));
  });

  test('a line that ends under the best so far promises nothing', () {
    // 100, 60, 101: rises 0.5 kg a week from 87 → 91, under the 101 already lifted.
    expect(StrengthProjection.of(_board([100, 60, 101])), isNull);
  });
}

Map<String, dynamic> _boardJson(String key, List<num?> weights) => {
      'key': key,
      'name': key,
      'entries': [
        for (final (i, w) in weights.indexed)
          {'sessionId': '$key$i', 'date': '2026-11-0${i + 1}', 'sessionNumber': i + 1, 'sets': 3, 'reps': '8', 'totalReps': 24, 'weight': w},
      ],
      'trend': const {},
    };
