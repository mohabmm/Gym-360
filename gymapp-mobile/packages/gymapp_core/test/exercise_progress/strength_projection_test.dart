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

  test('picks the most-trained weighted exercise', () {
    final json = {
      'summary': const {},
      'days': const [],
      'sessions': const [],
      'exercises': [
        ...(_boardJson([40, 42.5]))['exercises'] as List,
      ],
    };
    expect(StrengthProjection.of(ExerciseProgressModel.fromJson(json)), isNull);
  });
}

Map<String, dynamic> _boardJson(List<num> w) => {
      'exercises': [
        {
          'key': 'bench',
          'name': 'bench',
          'entries': [
            for (var i = 0; i < w.length; i++)
              {'sessionId': 'b$i', 'date': '2026-11-0${i + 1}', 'sessionNumber': i + 1, 'sets': 3, 'reps': '8', 'totalReps': 24, 'weight': w[i]},
          ],
          'trend': const {},
        },
      ],
    };
