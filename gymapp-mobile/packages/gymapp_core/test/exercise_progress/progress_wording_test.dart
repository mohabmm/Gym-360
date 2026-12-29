import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// How the numbers on "My Progress" are said: a member reads these words, not the numbers behind them.
const _ar = ExerciseProgressStrings(true);
const _en = ExerciseProgressStrings(false);

/// Each thing said, beside the words the member should read.
void _reads(List<(String?, String?)> said) {
  for (final (words, expected) in said) {
    expect(words, expected);
  }
}

MonthlyRecap _sessions(int sessions, {int before = 0, int month = 12}) =>
    MonthlyRecap(month: ProgressMonth(2026, month), sessions: sessions, previousSessions: before, volume: 0, previousVolume: 0);

MonthlyRecap _lifted(double volume, {double before = 0}) =>
    MonthlyRecap(month: const ProgressMonth(2026, 12), sessions: 0, previousSessions: 0, volume: volume, previousVolume: before);

void _against() => group('against last month', () {
      test('sessions: more, fewer or the same', () {
        _reads([
          (_en.sessionsVs(_sessions(5, before: 2)), '▲ 3 vs November'),
          (_ar.sessionsVs(_sessions(2, before: 5)), '▼ 3 عن نوفمبر'),
          (_ar.sessionsVs(_sessions(2, before: 2)), 'نفس نوفمبر'),
          (_en.sessionsVs(_sessions(1, month: 1)), '▲ 1 vs December'),
        ]);
      });

      test('kilos: in percent, and a change too small to see is "the same", never an arrow with 0%', () {
        _reads([
          (_en.volumeVs(_lifted(1206, before: 1000)), '▲ 21% vs November'),
          (_ar.volumeVs(_lifted(896, before: 1000)), '▼ 10% عن نوفمبر'),
          (_ar.volumeVs(_lifted(998, before: 1000)), 'نفس نوفمبر'),
          (_en.volumeVs(_lifted(1000)), null),
        ]);
      });

      test('kilos after a month with one session: what was lifted then, never "1201%"', () {
        _reads([
          (_ar.volumeVs(_lifted(31224, before: 2400)), 'نوفمبر كان 2,400 كجم'),
          (_en.volumeVs(_lifted(31224, before: 2400)), 'November was 2,400 kg'),
          (_en.volumeVs(_lifted(2000, before: 1000)), '▲ 100% vs November'),
        ]);
      });

      test('one session against the last of the same day', () {
        _reads([
          (_en.vsLastDay(7.6, 'Push Day'), '▲ 8% vs last Push Day'),
          (_ar.vsLastDay(-12, 'Push Day'), '▼ 12% عن آخر يوم الدفع'),
          (_ar.vsLastDay(0, 'Push Day'), 'زي آخر يوم الدفع'),
          (_en.vsLastDay(-0.4, null), 'Same as last Other'),
        ]);
      });
    });

/// The big number of the "weekly streak" tile and the word beside it.
void _streakTile() => test('a streak of two weeks reads «أسبوعين», never "2 أسبوع"', () {
      expect([1, 2, 3, 12].map(_ar.streakTile), [('أسبوع واحد', null), ('أسبوعين', null), ('3', 'أسابيع'), ('12', 'أسبوع')]);
      expect(_en.streakTile(2), ('2', 'weeks'));
    });

void _sets() => test('a set is «مجموعة» on every screen, as in the coach app, never sometimes «جولة»', () {
      expect([_ar.sets, _ar.setColumn, _ar.trendOver(5), _ar.setsThisMonth].where((t) => t.contains('جول')), isEmpty);
    });

void _amounts() => group('amounts', () {
      test('kilos are grouped in thousands, and time is hours and minutes', () {
        expect([950.4, 18420, 1234567].map((v) => _en.thousands(v.toDouble())), ['950', '18,420', '1,234,567']);
        expect([40, 60, 700].map(_en.hoursMinutes), ['40m', '1h', '11h 40m']);
        _reads([
          (_ar.hoursMinutes(700), '11 س 40 د'),
          (_ar.hoursMinutes(300), '5 ساعات'),
          (_ar.hoursMinutes(60), 'ساعة'),
          (_en.averagePerSession(175, 3), 'Avg 58 min / session'),
          (_ar.averagePerSession(176, 3), 'متوسط 59 دقيقة للحصة'),
        ]);
      });

      test('what was lifted, in cars: whole ones only, and none under one', () {
        _reads([
          (_en.sessionCars(1499), null),
          (_en.sessionCars(1500), 'As heavy as 1 car!'),
          (_ar.sessionCars(4600), 'ده وزن 3 عربيات!'),
          (_en.carsLine(1, ProgressAudience.member), "That's 1 car lifted this month!"),
          (_ar.carsLine(2, ProgressAudience.coach), 'العميل رفع ما يعادل عربيتين الشهر ده'),
        ]);
      });

      test('a record says how much above the best before it, or just that it is one', () {
        PersonalRecord record(Map<String, dynamic> entry, double? gain) => PersonalRecord(
              exercise: ExerciseHistoryModel.fromJson({'key': 'x', 'name': 'x', 'entries': const [], 'trend': const {}}),
              entry: ExerciseEntryModel.fromJson({'sessionId': 's', 'date': '2026-12-01', 'sessionNumber': 1, 'sets': 1, ...entry}),
              gain: gain,
            );
        final bench = {'reps': '8', 'weight': 62.5};
        final plank = {
          'reps': '95s',
          'measure': 'time',
          'bestSeconds': 95,
          'setEntries': [
            {'seconds': 95},
          ],
        };
        expect((_en.recordValue(record(bench, 2.5)), _en.recordGain(record(bench, 2.5))), ('62.5 kg', '▲ 2.5 kg'));
        expect((_ar.recordValue(record(plank, 15)), _ar.recordGain(record(plank, 15))), ('1:35', '▲ 15ث'));
        expect(_ar.recordGain(record(bench, null)), 'رقم قياسي');
      });
    });

void _counted() => group('counted things, one and many', () {
      test('in Arabic, with its own forms for one, two, a few and many', () {
        expect([1, 2, 5, 12].map(_ar.targetsSet),
            ['حدد مدربك لك هدف واحد', 'حدد مدربك لك هدفين', 'حدد مدربك لك 5 أهداف', 'حدد مدربك لك 12 هدف']);
        expect([1, 3].map(_ar.recordsTitle), ['رقم قياسي جديد', '3 أرقام قياسية جديدة']);
        expect([1, 4].map((n) => _ar.setsToggle(n, false)), ['مجموعة واحدة', '4 مجموعات']);
        expect(_ar.milestoneTitle(const Milestone.sessions(1)), 'أول حصة مع مدربك!');
        expect(_ar.milestoneTitle(const Milestone.sessions(10)), '10 حصص مع مدربك!');
      });

      test('in English, no "1 sessions" and no "5 session"', () {
        String of(String Function(int) say) => '${say(1)}, ${say(5)}';
        _reads([
          (of(_en.sessionsCount), '1 session, 5 sessions'),
          (of(_en.sessionsLeft), '1 session left in your package, 5 sessions left in your package'),
          (of(_en.recordsTitle), '1 new personal record, 5 new personal records'),
          (of(_en.targetsSet), 'Your coach set 1 target for you, Your coach set 5 targets for you'),
          (of(_en.bests), '1 new best, 5 new bests'),
          (of(_en.targetsHit), '1 coach target hit, 5 coach targets hit'),
          (of(_en.exercisesCount), '1 exercise, 5 exercises'),
          (of((n) => _en.setsToggle(n, false)), '1 set, 5 sets'),
          (of(_en.prsBadge), 'NEW PR, 5 PRs'),
          (of(_en.bestStreak), 'Best ever: 1 week, Best ever: 5 weeks'),
          (of(_en.sessionsLogged), '1 session with exercises logged, 5 sessions with exercises logged'),
          (of((n) => _en.milestoneTitle(Milestone.tonnes(n))), '1 tonne lifted!, 5 tonnes lifted!'),
          (of((n) => _en.milestoneTitle(Milestone.sessions(n))), 'Your first coached session!, 5 coached sessions!'),
        ]);
      });
    });

void _people() => group('names', () {
      test('the coach by name when known, never "Coach" and a blank', () {
        expect(_ar.coachLabel('أحمد'), 'كابتن أحمد');
        expect([null, ' '].map(_ar.coachLabel), ['مدربك', 'مدربك']);
        expect(_en.trainedAt('First Gym', 'Ahmed'), 'Trained at First Gym with Coach Ahmed');
        expect([null, ''].map((c) => _en.trainedAt('First Gym', c)), ['Trained at First Gym', 'Trained at First Gym']);
        expect(_en.startsWith('Ahmed'), endsWith('with Coach Ahmed'));
        expect(_en.startsWith(' '), endsWith('with your coach'));
      });

      test('muscles in the reader\'s language, and one the app has no word for as the library writes it', () {
        expect((_ar.muscle('Chest'), _en.muscle('Chest'), _en.muscle('FullBody')), ('الصدر', 'Chest', 'Full body'));
        expect((_ar.muscle('Neck'), _en.muscle('Neck')), ('Neck', 'Neck'));
      });
    });

void main() {
  _against();
  _streakTile();
  _sets();
  _amounts();
  _counted();
  _people();

  test('a target says its sets, reps or time, and kilos, with a dash for what the coach left out', () {
    String target({int? sets, String? reps, double? weight, int? seconds}) =>
        _en.target(ExerciseTargetModel(sets: sets, reps: reps, weight: weight, seconds: seconds));
    _reads([
      (target(sets: 3, reps: '8-10', weight: 62.5), '3 × 8-10 · 62.5 kg'),
      (target(reps: '10'), '- × 10'),
      (target(sets: 4), '4 × -'),
      (target(sets: 3, seconds: 90), '3 × 1:30'),
      (target(weight: 70, reps: ''), '70 kg'),
    ]);
  });
}
