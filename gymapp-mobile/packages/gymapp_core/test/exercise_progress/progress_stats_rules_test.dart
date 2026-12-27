import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'board_fixtures.dart';

/// One exercise as logged in one session.
typedef _Lift = ({String name, num? weight, num? volume, int sets, bool best, List<Map<String, num>> setEntries});

_Lift _lift(String name, {num? weight, num? volume, int sets = 3, bool best = false, List<Map<String, num>> setEntries = const []}) =>
    (name: name, weight: weight, volume: volume, sets: sets, best: best, setEntries: setEntries);

typedef _Day = ({String date, String? label, int? effort, List<_Lift> lifts});

_Day _day(String date, List<_Lift> lifts, {String? label, int? effort}) => (date: date, label: label, effort: effort, lifts: lifts);

/// A board as the API sends it, built from what was done each day.
ExerciseProgressModel _board(List<_Day> days, {Map<String, List<String>> muscles = const {}}) {
  final names = {for (final d in days) for (final l in d.lifts) l.name};
  return ExerciseProgressModel.fromJson({
    'summary': {'sessionsLogged': days.length, 'hasPaidPackage': true},
    'exercises': [
      for (final name in names)
        {'key': name, 'name': name, 'trend': const {}, 'muscleGroups': muscles[name], 'entries': _entriesOf(name, days)},
    ],
    'sessions': [
      for (final (i, d) in days.indexed)
        {
          'sessionId': 's$i',
          'sessionNumber': i + 1,
          'date': d.date,
          'dayLabel': d.label,
          'exerciseKeys': [for (final l in d.lifts) l.name],
          if (d.effort != null) 'coachRecap': {'effortRating': d.effort},
        },
    ],
  });
}

List<Map<String, Object?>> _entriesOf(String name, List<_Day> days) => [
      for (final (i, d) in days.indexed)
        for (final l in d.lifts.where((l) => l.name == name))
          {
            'sessionId': 's$i',
            'sessionNumber': i + 1,
            'date': d.date,
            'sets': l.sets,
            'reps': '10',
            'weight': l.weight,
            'volume': l.volume,
            'isPersonalBest': l.best,
            'setEntries': l.setEntries,
          },
    ];

const _nov = ProgressMonth(2026, 11);

void main() {
  group('the month in numbers', () {
    test('counts the coach targets that were met', () {
      expect(MonthlyRecap.of(trialBoard(), _nov).targetsHit, 1);
    });

    test('sets of a session are added up over its exercises', () {
      final board = _board([_day('2026-11-02', [_lift('squat', sets: 4), _lift('row', sets: 3)])]);
      expect(SessionTotals.of(board, board.sessions.single).sets, 7);
    });

    test('a later month is only later: not the same month, nor an earlier year', () {
      expect(_nov.isAfter(_nov), isFalse);
      expect(_nov.isAfter(const ProgressMonth(2026, 10)), isTrue);
      expect(const ProgressMonth(2026, 12).isAfter(const ProgressMonth(2027, 1)), isFalse);
    });
  });

  group('how hard a day was', () {
    int levelOn(ExerciseProgressModel board, int day) => HeatmapMonth.of(board, _nov).days.firstWhere((d) => d.date?.day == day).level;

    test('by weight lifted: from 85% of the heaviest day is hard, from half is medium, less is light', () {
      final board = _board([
        for (final (date, volume) in [('2026-11-01', 1000), ('2026-11-02', 850), ('2026-11-03', 500), ('2026-11-04', 499)])
          _day(date, [_lift('squat', volume: volume)]),
      ]);
      expect([for (final d in [1, 2, 3, 4]) levelOn(board, d)], [3, 3, 2, 1]);
    });

    test("a day with no weights goes by the coach's effort rating, and still counts as trained", () {
      final board = _board([
        for (final (date, effort) in [('2026-11-01', 5), ('2026-11-02', 4), ('2026-11-03', 3), ('2026-11-04', 2), ('2026-11-05', null)])
          _day(date, [_lift('plank')], effort: effort),
      ]);
      expect([for (final d in [1, 2, 3, 4, 5, 6]) levelOn(board, d)], [3, 3, 2, 1, 1, 0]);
    });
  });

  test('records of the month: the newest first, and a first-ever lift has no gain to show', () {
    final board = _board([
      _day('2026-11-02', [_lift('squat', weight: 100, best: true)]),
      _day('2026-11-09', [_lift('row', weight: 50, best: true)]),
    ]);

    final records = PersonalRecord.inMonth(board, _nov);

    expect(records.map((r) => (r.exercise.name, r.gain)), [('row', null), ('squat', null)]);
  });

  group('muscle balance card', () {
    MuscleBalance balance(int knownSets, List<String> muscles) => MuscleBalance.of(
        _board([_day('2026-11-02', [_lift('squat', sets: knownSets), _lift('my own exercise', sets: 5)])], muscles: {'squat': muscles}), _nov);

    test('needs half the month\'s sets on known muscles, over two groups at least', () {
      expect(balance(5, ['Legs', 'Core']).isMeaningful, isTrue, reason: '5 of 10 sets');
      expect(balance(4, ['Legs', 'Core']).isMeaningful, isFalse, reason: '4 of 9 sets');
      expect(balance(5, ['Legs']).isMeaningful, isFalse, reason: 'one group is no balance');
    });
  });

  _highlightTests();
  _milestoneTests();
}

void _highlightTests() {
  group('a session card', () {
    test('compares with the last session of the same day label, not the first nor another day', () {
      final board = _board([
        _day('2026-11-02', [_lift('squat', volume: 1000)], label: 'Legs'),
        _day('2026-11-04', [_lift('squat', volume: 2000)], label: 'Legs'),
        _day('2026-11-06', [_lift('squat', volume: 500)], label: 'Push'),
        _day('2026-11-09', [_lift('squat', volume: 2200)], label: 'Legs'),
      ]);
      expect(SessionHighlights.of(board, board.sessions.last).volumeChangePercent, closeTo(10, 0.001));
    });

    test('compares nothing without a day label, or when either session had no weights', () {
      double? changeAfter(num? before, num? now, {String? label = 'Legs'}) {
        final board = _board([
          _day('2026-11-02', [_lift('squat', volume: before)], label: label),
          _day('2026-11-09', [_lift('squat', volume: now)], label: label),
        ]);
        return SessionHighlights.of(board, board.sessions.last).volumeChangePercent;
      }

      expect([changeAfter(1000, 1100, label: null), changeAfter(null, 1100), changeAfter(1000, null)], [null, null, null]);
    });

    test('shows the heaviest set of the whole session with its own reps', () {
      final board = _board([
        _day('2026-11-02', [
          _lift('bench', weight: 60, setEntries: [{'reps': 12, 'weight': 50}, {'reps': 6, 'weight': 60}, {'reps': 10, 'weight': 55}]),
          _lift('squat', weight: 100, setEntries: [{'reps': 5, 'weight': 100}, {'reps': 8, 'weight': 80}]),
          _lift('row', weight: 40),
        ]),
      ]);
      final h = SessionHighlights.of(board, board.sessions.single);
      expect((h.topRow?.exercise.name, h.topWeight, h.topReps), ('squat', 100, 5));
    });

    test('names the muscles trained, the one with most sets first', () {
      final board = _board(
        [_day('2026-11-02', [_lift('curl', sets: 2), _lift('row', sets: 3), _lift('pull up', sets: 3)])],
        muscles: {'curl': ['Biceps'], 'row': ['Back'], 'pull up': ['Back', 'Biceps']},
      );
      expect(SessionHighlights.of(board, board.sessions.single).muscles, ['Back', 'Biceps']);
    });
  });
}

void _milestoneTests() {
  Milestone? crossed({int from = 0, int to = 0, double tonnesFrom = 0, double tonnesTo = 0}) =>
      Milestone.crossed(sessionsBefore: from, sessionsNow: to, tonnesBefore: tonnesFrom, tonnesNow: tonnesTo);

  test('a milestone is celebrated once: on reaching the number, not again on the next session', () {
    expect(crossed(from: 9, to: 10), const Milestone.sessions(10));
    expect(crossed(from: 10, to: 11), isNull);
    expect(crossed(tonnesFrom: 4.9, tonnesTo: 5), const Milestone.tonnes(5));
    expect(crossed(tonnesFrom: 5, tonnesTo: 5.4), isNull);
    expect(crossed(tonnesFrom: 0.5, tonnesTo: 12), const Milestone.tonnes(10), reason: 'the biggest one passed');
  });
}
