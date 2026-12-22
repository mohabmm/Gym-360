import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/home/domain/journey_snapshot.dart';

import '../../exercise_progress_fixtures.dart';

SessionPackageModel _package({
  String id = 'p1',
  int total = 12,
  int left = 8,
  String status = 'Active',
  bool trial = false,
  String? coach = 'Bassem',
}) =>
    SessionPackageModel(
      id: id,
      trainerId: 't1',
      trainerName: coach,
      totalSessions: total,
      remainingSessions: left,
      usedSessions: total - left,
      status: status,
      isTrial: trial,
    );

void main() {
  // Sunday 8 Nov 2026: the fixture's last session day. The Arabic week starts on Saturday 7 Nov.
  final now = DateTime(2026, 11, 8, 18);

  group('stage', () {
    test('nothing assigned and nothing logged is a fresh member', () {
      final j = JourneySnapshot.of(board: null, packages: const [], now: now);
      expect(j.stage, JourneyStage.fresh);
      expect(j.hasHistory, isFalse);
      expect(j.nextMilestone, isNull);
    });

    test('an active package with sessions left is active, with the ring numbers', () {
      final j = JourneySnapshot.of(board: trialBoard(paid: true), packages: [_package()], now: now);
      expect(j.stage, JourneyStage.active);
      expect(j.sessionsLeft, 8);
      expect(j.sessionsTotal, 12);
      expect(j.leftFraction, closeTo(8 / 12, 0.001));
      expect(j.coachName, 'Bassem');
      expect(j.isLow, isFalse);
      expect(j.renewPackageId, isNull);
    });

    test('several active packages add up', () {
      final j = JourneySnapshot.of(
        board: null,
        packages: [_package(id: 'a', total: 12, left: 5), _package(id: 'b', total: 8, left: 8)],
        now: now,
      );
      expect(j.sessionsLeft, 13);
      expect(j.sessionsTotal, 20);
      expect(j.isLow, isFalse);
    });

    test('a paid package at 3 or fewer is low and carries its id for the renew request', () {
      final j = JourneySnapshot.of(board: null, packages: [_package(id: 'low', left: 3)], now: now);
      expect(j.stage, JourneyStage.active);
      expect(j.isLow, isTrue);
      expect(j.renewPackageId, 'low');
    });

    test('a free trial is never "low": the trial card makes the offer', () {
      final j = JourneySnapshot.of(board: null, packages: [_package(total: 3, left: 1, trial: true)], now: now);
      expect(j.isTrial, isTrue);
      expect(j.isLow, isFalse);
      expect(j.renewPackageId, isNull);
    });

    test('history without an active package is finished and renews from the last paid package', () {
      final j = JourneySnapshot.of(
        board: trialBoard(paid: true),
        packages: [_package(id: 'old', left: 0, status: 'Exhausted')],
        now: now,
      );
      expect(j.stage, JourneyStage.finished);
      expect(j.renewPackageId, 'old');
      expect(j.coachName, 'Bassem');
      expect(j.sessionsLeft, 0);
    });

    test('an active package with nothing left counts as finished', () {
      final j = JourneySnapshot.of(board: null, packages: [_package(left: 0)], now: now);
      expect(j.stage, JourneyStage.finished);
    });
  });

  group('numbers from the board', () {
    test('lifetime sessions and tonnes, latest session and days since', () {
      final j = JourneySnapshot.of(board: trialBoard(), packages: [_package()], now: DateTime(2026, 11, 10, 9));
      expect(j.totalSessions, 3);
      // 1560 + 1875 + 1500 kg.
      expect(j.tonnes, closeTo(4.935, 0.0001));
      expect(j.latestSession?.sessionNumber, 3);
      expect(j.daysSinceLatest, 2);
      expect(j.latestHighlights?.recap.personalBests, 1);
    });

    test('this week marks the days trained, counted from Saturday in Arabic', () {
      final j = JourneySnapshot.of(board: trialBoard(), packages: [_package()], now: now);
      // Week of Sat 7 Nov: only Sun 8 Nov has a session (1 and 3 Nov were the week before).
      expect(j.weekDays, [false, true, false, false, false, false, false]);
      expect(j.todayIndex, 1);
      expect(j.sessionsThisWeek, 1);
    });

    test('the week starts on Monday when asked', () {
      final j = JourneySnapshot.of(
          board: trialBoard(), packages: [_package()], now: now, firstWeekday: DateTime.monday);
      // Week of Mon 2 Nov: Tue 3 Nov and Sun 8 Nov.
      expect(j.weekDays, [false, true, false, false, false, false, true]);
      expect(j.todayIndex, 6);
    });

    test('the coach name falls back when no package names one', () {
      final j = JourneySnapshot.of(
          board: null, packages: [_package(coach: null)], now: now, fallbackCoachName: ' Omar ');
      expect(j.coachName, 'Omar');
    });
  });

  group('next milestone', () {
    test('3 sessions: 2 to go to 5, bar measured from the first milestone', () {
      final m = NextSessionMilestone.of(3)!;
      expect(m.target, 5);
      expect(m.left, 2);
      expect(m.previous, 1);
      expect(m.progress, closeTo(0.5, 0.001));
    });

    test('exactly on a milestone aims at the next one', () {
      final m = NextSessionMilestone.of(5)!;
      expect(m.target, 10);
      expect(m.left, 5);
      expect(m.progress, 0);
    });

    test('past the last milestone there is none', () {
      expect(NextSessionMilestone.of(Milestone.sessionSteps.last), isNull);
    });
  });
}
