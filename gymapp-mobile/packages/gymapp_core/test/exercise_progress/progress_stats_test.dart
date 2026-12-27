import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'board_fixtures.dart';

/// A board with one bench-press session per date (weights in order) and optional muscles.
ExerciseProgressModel _bench(List<(String date, num weight)> sessions, {List<String> muscles = const [], int minutes = 60}) {
  final entries = [
    for (final (i, (date, weight)) in sessions.indexed)
      {
        'sessionId': 's$i',
        'date': date,
        'sessionNumber': i + 1,
        'dayLabel': 'Push Day',
        'sets': 3,
        'reps': '10',
        'totalReps': 30,
        'weight': weight,
        'volume': weight * 30,
        'isPersonalBest': i > 0 && sessions.take(i).every((s) => s.$2 < weight),
      },
  ];
  return ExerciseProgressModel.fromJson({
    'summary': {'sessionsLogged': sessions.length, 'hasPaidPackage': true},
    'exercises': [
      {'key': 'bench', 'name': 'Bench press', 'entries': entries, 'trend': const {}, 'muscleGroups': muscles},
    ],
    'sessions': [
      for (final (i, (date, _)) in sessions.indexed)
        {'sessionId': 's$i', 'sessionNumber': i + 1, 'date': date, 'dayLabel': 'Push Day', 'exerciseKeys': ['bench'], 'durationMinutes': minutes},
    ],
  });
}

void main() {
  group('ProgressMonth', () {
    test('wraps across the year', () {
      expect((const ProgressMonth(2026, 1).previous, const ProgressMonth(2026, 12).next),
          (const ProgressMonth(2025, 12), const ProgressMonth(2027, 1)));
      expect(const ProgressMonth(2026, 2).daysInMonth, 28);
      expect(const ProgressMonth(2027, 1).isAfter(const ProgressMonth(2026, 12)), isTrue);
    });
  });

  group('MonthlyRecap', () {
    test('counts the month only and compares with the month before', () {
      final board = _bench([('2026-10-30', 50), ('2026-11-02', 55), ('2026-11-09', 60)]);

      final nov = MonthlyRecap.of(board, const ProgressMonth(2026, 11));

      expect((nov.sessions, nov.volume, nov.minutes, nov.personalBests), (2, 55 * 30 + 60 * 30, 120, 2));
      expect((nov.previousSessions, nov.sessionsChange, nov.volumeChangePercent!.round()), (1, 1, 130));
      expect(nov.cars, 2);
    });

    test('no session lengths from an older server leaves minutes null', () {
      final json = trialBoardJson();
      final recap = MonthlyRecap.of(ExerciseProgressModel.fromJson(json), const ProgressMonth(2026, 11));
      expect(recap.minutes, isNull);
      expect(recap.volumeChangePercent, isNull);
    });
  });

  group('WeeklyStreak', () {
    test('runs across the new year and survives a week still in progress', () {
      final board = _bench([('2026-12-22', 50), ('2026-12-29', 50), ('2027-01-05', 50)]);

      // Wednesday 20 Jan: neither this week nor last week had a session → broken.
      expect(WeeklyStreak.of(board, DateTime(2027, 1, 20)).current, 0);
      // Monday 11 Jan: the current week has only started, so last week's run still counts.
      final streak = WeeklyStreak.of(board, DateTime(2027, 1, 11));
      expect(streak.current, 3);
      expect(streak.best, 3);
    });

    test('a Saturday and the Monday nine days later are two gym weeks in a row', () {
      final board = _bench([('2026-12-12', 50), ('2026-12-21', 50)]);

      expect(WeeklyStreak.of(board, DateTime(2026, 12, 22)).current, 2);
    });

    test('best keeps the longest run even after a gap', () {
      final board = _bench([('2026-10-05', 50), ('2026-10-12', 50), ('2026-10-19', 50), ('2026-11-09', 50)]);
      final streak = WeeklyStreak.of(board, DateTime(2026, 11, 10));
      expect(streak.current, 1);
      expect(streak.best, 3);
    });
  });

  group('HeatmapMonth', () {
    test('November 2026 starts on Sunday: 6 blanks from Monday, 1 from Saturday', () {
      final board = _bench([('2026-11-02', 40), ('2026-11-09', 80)]);
      const nov = ProgressMonth(2026, 11);

      final monday = HeatmapMonth.of(board, nov);
      expect(monday.days.takeWhile((d) => d.date == null).length, 6);
      expect(monday.days.where((d) => d.date != null).length, 30);

      final saturday = HeatmapMonth.of(board, nov, firstWeekday: DateTime.saturday);
      expect(saturday.days.takeWhile((d) => d.date == null).length, 1);
    });

    // Three letters cut from each day («إثن», «خمي») stood over the circles.
    test('the day names over the circles are whole words, from the first day of the week', () {
      expect(const ExerciseProgressStrings(true).weekdayHeaders(), ['سبت', 'أحد', 'اتنين', 'تلات', 'أربع', 'خميس', 'جمعة']);
      expect(const ExerciseProgressStrings(false).weekdayHeaders(), ['S', 'S', 'M', 'T', 'W', 'T', 'F'],
          reason: 'a gym week in Egypt starts on Saturday, whatever the language');
    });

    test('levels scale with the day\'s volume against the month\'s heaviest', () {
      final heat = HeatmapMonth.of(_bench([('2026-11-02', 40), ('2026-11-09', 80)]), const ProgressMonth(2026, 11));
      int levelOn(int day) => heat.days.firstWhere((d) => d.date?.day == day).level;

      expect([levelOn(9), levelOn(2), levelOn(3)], [3, 2, 0]);
      expect(heat.trainedDays, 2);
    });
  });

  group('PersonalRecord', () {
    test('one per exercise for the month, with the gain over the earlier best', () {
      final board = _bench([('2026-10-20', 60), ('2026-11-02', 65), ('2026-11-09', 70)]);

      final records = PersonalRecord.inMonth(board, const ProgressMonth(2026, 11));

      expect((records.length, records.single.value, records.single.gain), (1, 70, 5));
      expect(PersonalRecord.inMonth(board, const ProgressMonth(2026, 12)), isEmpty);
    });
  });

  group('MuscleBalance', () {
    test('hidden when exercises carry no muscles', () {
      final balance = MuscleBalance.of(_bench([('2026-11-02', 60)]), const ProgressMonth(2026, 11));
      expect(balance.isMeaningful, isFalse);
      expect(balance.coverage, 0);
    });

    test('counts sets per group and names the lagging major group', () {
      final balance = MuscleBalance.of(_bench([('2026-11-02', 60)], muscles: ['Chest', 'Triceps']), const ProgressMonth(2026, 11));
      expect(balance.isMeaningful, isTrue);
      expect((balance.groups.first.key, balance.topSets, balance.behind), ('Chest', 3, 'Back'));
    });
  });

  group('SessionHighlights', () {
    test('volume change against the previous session of the same day and the heaviest set', () {
      final board = _bench([('2026-11-02', 60), ('2026-11-09', 66)]);
      final h = SessionHighlights.of(board, board.sessions.last);

      expect(h.volumeChangePercent!.round(), 10);
      expect(h.topWeight, 66);
      expect(h.topReps, 10);
      expect(h.totals.personalBests, 1);
    });
  });

  group('Milestone', () {
    test('picks the biggest step crossed; tonnes outrank sessions', () {
      Milestone? crossed(int s0, int s1, double t0, double t1) =>
          Milestone.crossed(sessionsBefore: s0, sessionsNow: s1, tonnesBefore: t0, tonnesNow: t1);

      expect(
        [crossed(8, 10, 0.5, 0.9), crossed(9, 10, 4.8, 5.2), crossed(3, 30, 0, 0), crossed(11, 12, 6, 7)],
        [const Milestone.sessions(10), const Milestone.tonnes(5), const Milestone.sessions(25), null],
      );
    });

    test('lifetime totals come from every entry', () {
      final totals = Milestone.totalsOf(_bench([('2026-11-02', 50), ('2026-11-09', 50)]));
      expect(totals.sessions, 2);
      expect(totals.tonnes, 3.0);
    });
  });
}
