import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/home/domain/journey_snapshot.dart';

import '../../exercise_progress_fixtures.dart';
import 'journey_fixtures.dart';

// Sunday 8 Nov 2026: the fixture's last session day. The Arabic week starts on Saturday 7 Nov.
final _now = DateTime(2026, 11, 8, 18);

JourneySnapshot _journey(List<SessionPackageModel> packages, {ExerciseProgressModel? board}) =>
    JourneySnapshot.of(recorded: CoachRecord(board: board), packages: packages, now: _now);

void main() {
  group('stage', _stageTests);
  group('renewing', _renewTests);
  group('past the trial', _pastTrialTests);
  group('numbers from the board', _boardTests);
  group('this week', _weekTests);
  group('next milestone', _milestoneTests);
}

void _pastTrialTests() {
  final bought = {
    'priced in price': finishedPackage.copyWith(price: 1800),
    'priced in totalPrice': finishedPackage.copyWith(totalPrice: const MoneyModel(amount: 1800)),
    'running, not a trial': runningPackage,
  };
  for (final MapEntry(key: how, value: package) in bought.entries) {
    test('a trial followed by a package ($how) is past the trial, also once that package is used up', () {
      final balance = PackageBalance.of([finishedTrial, package]);

      expect(balance.trialStageOver, isTrue);
      expect(balance.finishedTrial, isNull);
    });
  }

  test('a member who only ever had the free trial is at "trial ended"', () {
    final balance = PackageBalance.of([finishedTrial]);

    expect(balance.trialStageOver, isFalse);
    expect(balance.finishedTrial?.id, 'trial');
  });

  test('a used-up package that cost nothing does not end the trial stage', () {
    expect(PackageBalance.of([finishedTrial, finishedPackage]).finishedTrial?.id, 'trial');
  });

  test('renew names the most recent package and its coach, though the server lists the oldest first', () {
    final j = _journey([
      boughtPackage('spring', coach: 'Omar', at: DateTime(2026, 3, 1)),
      boughtPackage('autumn', coach: 'Bassem', at: DateTime(2026, 9, 1)),
      finishedTrial.copyWith(trainerName: 'Hany', assignedAt: DateTime(2026, 1, 5)),
    ]);

    expect(j.renewPackageId, 'autumn');
    expect(j.coachName, 'Bassem');
  });
}

void _stageTests() {
  test('nothing assigned and nothing logged is a fresh member', () {
    final j = _journey(const []);
    expect(j.stage, JourneyStage.fresh);
    expect(j.hasHistory, isFalse);
    expect(j.nextMilestone, isNull);
  });

  test('a running package is active, with the ring numbers and the coach', () {
    final j = _journey([runningPackage], board: trialBoard(paid: true));
    expect(j.stage, JourneyStage.active);
    expect((j.sessionsLeft, j.sessionsTotal), (8, 12));
    expect(j.leftFraction, closeTo(8 / 12, 0.001));
    expect(j.coachName, 'Bassem');
  });

  test('several running packages add up', () {
    final j = _journey([runningPackage.copyWith(id: 'a', remainingSessions: 5), runningPackage.copyWith(id: 'b', totalSessions: 8)]);
    expect((j.sessionsLeft, j.sessionsTotal), (13, 20));
    expect(j.isLow, isFalse);
  });

  test('history without a running package is finished', () {
    final j = _journey([finishedPackage], board: trialBoard(paid: true));
    expect(j.stage, JourneyStage.finished);
    expect(j.sessionsLeft, 0);
    expect(j.coachName, 'Bassem');
  });

  test('an active package with nothing left counts as finished', () {
    expect(_journey([runningPackage.copyWith(remainingSessions: 0)]).stage, JourneyStage.finished);
  });
}

void _renewTests() {
  test('a healthy package asks for nothing', () {
    final j = _journey([runningPackage]);
    expect(j.isLow, isFalse);
    expect(j.renewPackageId, isNull);
  });

  test('a paid package at 3 or fewer is low and carries its id for the renew request', () {
    final j = _journey([runningPackage.copyWith(id: 'low', remainingSessions: 3)]);
    expect(j.isLow, isTrue);
    expect(j.renewPackageId, 'low');
  });

  test('with a new package beside the one running out there is nothing to renew', () {
    final j = _journey([runningPackage.copyWith(id: 'old', remainingSessions: 1), runningPackage.copyWith(id: 'new')]);

    expect((j.isLow, j.renewPackageId), (false, null));
  });

  test('with two running out, the newer one is renewed, with its coach', () {
    final j = _journey([
      runningPackage.copyWith(id: 'a', remainingSessions: 1, trainerName: 'Omar', assignedAt: DateTime(2026, 9, 1)),
      runningPackage.copyWith(id: 'b', remainingSessions: 2, trainerName: 'Bassem', assignedAt: DateTime(2026, 10, 1)),
    ]);

    expect((j.isLow, j.renewPackageId, j.coachName), (true, 'b', 'Bassem'));
  });

  test('a free trial beside a bought package is not "a free trial"', () {
    final j = _journey([runningPackage.copyWith(id: 'gift', isTrial: true), runningPackage]);

    expect(j.isTrial, isFalse);
  });

  test('the coach is the one they train with now, not the one of an older or a finished package', () {
    final finished = boughtPackage('old', coach: 'Hany', at: DateTime(2026, 11, 1));
    final now = runningPackage.copyWith(trainerName: 'Omar', assignedAt: DateTime(2026, 10, 1));

    expect(_journey([finished, now]).coachName, 'Omar');
    expect(_journey([finished, now.copyWith(trainerName: null)]).coachName, 'Hany');
  });

  test('a free trial is never "low": the trial card makes the offer', () {
    final j = _journey([runningPackage.copyWith(totalSessions: 3, remainingSessions: 1, isTrial: true)]);
    expect(j.isTrial, isTrue);
    expect(j.isLow, isFalse);
    expect(j.renewPackageId, isNull);
  });

  test('a finished member renews from the last paid package, not the trial', () {
    expect(_journey([finishedTrial, finishedPackage]).renewPackageId, 'old');
  });

  test('a member who only ever had the trial has no paid package to renew', () {
    expect(_journey([finishedTrial]).renewPackageId, isNull);
  });
}

void _boardTests() {
  test('lifetime sessions and tonnes', () {
    final j = _journey([runningPackage], board: trialBoard());
    expect(j.totalSessions, 3);
    // 1560 + 1875 + 1500 kg.
    expect(j.tonnes, closeTo(4.935, 0.0001));
  });

  test('the latest session, its wins and the days since', () {
    final j = JourneySnapshot.of(recorded: CoachRecord(board: trialBoard()), packages: [runningPackage], now: DateTime(2026, 11, 10, 9));
    expect(j.latestSession?.sessionNumber, 3);
    expect(j.latestHighlights?.recap.personalBests, 1);
    expect(j.daysSince.latest, 2);
  });

  test('without a board there are no numbers and no latest session', () {
    final j = _journey([runningPackage]);
    expect((j.totalSessions, j.tonnes, j.streak.current), (0, 0.0, 0));
    expect(j.latestSession, isNull);
    expect(j.daysSince.latest, isNull);
  });

  test('the coach name falls back when no package names one', () {
    final j = JourneySnapshot.of(
        recorded: const CoachRecord(), packages: [runningPackage.copyWith(trainerName: null)], now: _now, fallbackCoachName: ' Omar ');
    expect(j.coachName, 'Omar');
  });
}

void _weekTests() {
  test('marks the days trained, counted from Saturday in Arabic', () {
    final j = _journey([runningPackage], board: trialBoard());
    // Week of Sat 7 Nov: only Sun 8 Nov has a session (1 and 3 Nov were the week before).
    expect(j.weekDays, [false, true, false, false, false, false, false]);
    expect((j.todayIndex, j.sessionsThisWeek), (1, 1));
  });

  test('the weeks in a row count sessions the coach logged without their exercises, as the week above does', () {
    // Gym weeks from Sat 24 Oct, 31 Oct and 7 Nov; the coach wrote exercises for none of them.
    final attended = [DateTime(2026, 10, 26, 18), DateTime(2026, 11, 2, 18), DateTime(2026, 11, 7, 18)];
    final j = JourneySnapshot.of(recorded: CoachRecord(attendedOn: attended), packages: [runningPackage], now: _now);

    expect((j.streak.current, j.streak.best, j.sessionsThisWeek), (3, 3, 1));
  });

  // Three sessions in one day said "1 session" beside "3 coached sessions".
  test('counts sessions and not days, and a session with its exercises once', () {
    final day = DateTime(2026, 11, 8, 10);
    final attended = [day, day.add(const Duration(hours: 2)), day.add(const Duration(hours: 8))];
    final j = JourneySnapshot.of(
        recorded: CoachRecord(board: trialBoard(), attendedOn: attended), packages: [runningPackage], now: _now);
    expect((j.sessionsThisWeek, j.weekDays.where((d) => d)), (3, hasLength(1)));
  });

  test('starts on Monday when asked', () {
    final j = JourneySnapshot.of(
        recorded: CoachRecord(board: trialBoard()), packages: [runningPackage], now: _now, firstWeekday: DateTime.monday);
    // Week of Mon 2 Nov: Tue 3 Nov and Sun 8 Nov.
    expect(j.weekDays, [false, true, false, false, false, false, true]);
    expect(j.todayIndex, 6);
  });

  // Egypt moves its clocks twice a year, so two midnights can be 23 or 25 hours apart. These
  // only bite when the tests run on Egypt's clock: TZ=Africa/Cairo flutter test.
  test('the week the clocks go back ticks the day of the session, not the day before', () {
    // Clocks go back on the night of Thu 29 Oct 2026. The session was on Sunday 25.
    final week = TrainingWeek(DateTime(2026, 10, 30, 12), DateTime.saturday);
    expect(week.sessionsOf(CoachRecord(attendedOn: [DateTime(2026, 10, 25, 18)])), [0, 1, 0, 0, 0, 0, 0]);
  });

  test('the week the clocks go forward counts every day since the last session', () {
    // Clocks go forward on Fri 24 Apr 2026.
    final week = TrainingWeek(DateTime(2026, 4, 26, 9), DateTime.saturday);
    expect(week.daysSince(DateTime(2026, 4, 22, 20)), 4);
  });

  test('a session dated after today never gives negative days', () {
    final week = TrainingWeek(_now, DateTime.saturday);
    expect(week.daysSince(DateTime(2026, 11, 9)), 0);
    expect(week.daysSince(null), isNull);
  });
}

void _milestoneTests() {
  test('3 sessions: 2 to go to 5, bar measured from the first milestone', () {
    final m = NextSessionMilestone.of(3)!;
    expect((m.target, m.left, m.previous), (5, 2, 1));
    expect(m.progress, closeTo(0.5, 0.001));
  });

  test('exactly on a milestone aims at the next one', () {
    final m = NextSessionMilestone.of(5)!;
    expect((m.target, m.left), (10, 5));
    expect(m.progress, 0);
  });

  test('home counts every session logged as done, not only those with recorded exercises', () {
    // The board holds 3 sessions with exercises; the coach logged 10 sessions in all.
    final j = JourneySnapshot.of(recorded: CoachRecord(board: trialBoard()), packages: [runningPackage], now: _now).countingAttended(10);

    expect(j.totalSessions, 10);
    expect((j.nextMilestone?.target, j.nextMilestone?.left), (25, 15));
  });

  test('sessions logged without exercises still count as history before any board exists', () {
    final j = JourneySnapshot.of(recorded: const CoachRecord(), packages: const [], now: _now).countingAttended(2);

    expect((j.stage, j.totalSessions, j.hasHistory), (JourneyStage.finished, 2, true));
  });

  test('a board that already holds every session is left as it is', () {
    final j = JourneySnapshot.of(recorded: CoachRecord(board: trialBoard()), packages: [runningPackage], now: _now);

    expect(identical(j.countingAttended(3), j), isTrue);
  });

  test('past the last milestone there is none', () {
    expect(NextSessionMilestone.of(Milestone.sessionSteps.last), isNull);
  });
}
