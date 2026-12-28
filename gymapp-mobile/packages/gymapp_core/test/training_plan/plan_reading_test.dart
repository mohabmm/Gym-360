import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

void _clientPlanTests() {
  test('a plan with nothing done yet is not finished, and an empty plan never is', () {
    expect(PlanCursorModel.fromJson(const {'nextDayKey': 'd1', 'total': 3}).finished, isFalse);
    expect(PlanCursorModel.fromJson(const {}).finished, isFalse, reason: 'no workouts at all');
    expect(PlanCursorModel.fromJson(const {'lastDoneIndex': 2, 'total': 3}).finished, isTrue);
  });

  test('the server says what was done: today, which days, this week and this month', () {
    final cursor = PlanCursorModel.fromJson(const {'doneToday': true, 'doneKeys': ['d1', 'd2'], 'lastDoneIndex': 1, 'total': 4});
    final stats = PlanWeekStatsModel.fromJson(const {'thisWeek': 2, 'weekTarget': 3, 'thisMonth': 7, 'lastWorkoutOn': '2026-12-25'});

    expect((cursor.doneToday, cursor.doneCount), (true, 2));
    expect(cursor.doneKeys, ['d1', 'd2']);
    expect((stats.thisWeek, stats.weekTarget, stats.thisMonth, stats.lastWorkoutOn), (2, 3, 7, DateTime(2026, 12, 25)));
  });

  test("a client's plan shows its own length, days, dates and limit", () {
    final plan = TrainingPlanSummaryModel.fromJson(const {
      'id': 'p1',
      'traineeId': 'm1',
      'trainerId': 't1',
      'name': 'Strength',
      'nameAr': 'قوة',
      'durationWeeks': 6,
      'daysPerWeek': 4,
      'workoutCount': 24,
      'startDate': '2026-12-01',
      'updatedAt': '2026-12-20T10:00:00',
      'status': 'Archived',
      'limit': 'OneWeek',
      'endsOn': '2026-12-07',
      'hasEnded': true,
    });

    expect((plan.traineeId, plan.trainerId), ('m1', 't1'));
    expect((plan.durationWeeks, plan.daysPerWeek, plan.workoutCount), (6, 4, 24));
    expect((plan.startDate, plan.endsOn, plan.updatedAt.day), (DateTime(2026, 12), DateTime(2026, 12, 7), 20));
    expect((plan.isActive, plan.isStarter, plan.isOneWeek, plan.hasEnded), (false, false, true, true));
    expect((plan.displayName(true), plan.displayName(false)), ('قوة', 'Strength'));
  });

  test('a plan with no limit and no status in the reply is a normal running plan', () {
    final plan = TrainingPlanSummaryModel.fromJson(const {'id': 'p1', 'name': 'P'});

    expect((plan.isActive, plan.isStarter, plan.isOneWeek, plan.hasEnded, plan.endsOn), (true, false, false, false, null));
    expect(plan.displayName(true), 'P', reason: 'no Arabic name');
  });
}

void _planEditingTests() {
  test('days a week is the fullest week, not the first', () {
    PlanWeekModel week(int n, int days) => PlanWeekModel(week: n, days: [for (var i = 0; i < days; i++) PlanDayModel(title: '$i')]);

    expect(PlanDocumentModel(weeks: [week(1, 2), week(2, 4), week(3, 3)]).daysPerWeek, 4);
    expect(const PlanDocumentModel().daysPerWeek, 0);
  });

  test("a gym's sample template can't be edited unless the server says so", () {
    final sample = PlanTemplateSummaryModel.fromJson(const {'id': 't', 'scope': 'Gym', 'name': 'A', 'isSample': true});
    final mine = PlanTemplateSummaryModel.fromJson(const {'id': 't', 'name': 'A', 'canEdit': true, 'durationWeeks': 8, 'daysPerWeek': 5});

    expect((sample.isGymTemplate, sample.isSample, sample.canEdit), (true, true, false));
    expect((mine.isGymTemplate, mine.isSample, mine.canEdit, mine.durationWeeks, mine.daysPerWeek), (false, false, true, 8, 5));
  });

  test('a ready program is for beginners unless it is marked intermediate', () {
    PlanProgramSummaryModel program(String level) => PlanProgramSummaryModel.fromJson(
        {'key': 'k', 'name': 'Push', 'nameAr': 'دفع', 'description': 'd', 'descriptionAr': 'و', 'level': level, 'category': 'cardio'});

    expect((program('Beginner').isBeginner, program('Intermediate').isBeginner), (true, false));
    expect((program('Beginner').displayDescription(true), program('Beginner').displayDescription(false)), ('و', 'd'));
    expect(program('Beginner').category, ProgramCategory.cardio);
  });
}

void _historyTests() {
  test('the weight trend of an exercise: first, latest and best', () {
    final trend = PlanExerciseTrendModel.fromJson(const {
      'identity': 'squat',
      'name': 'Squat',
      'nameAr': 'سكوات',
      'points': [{'on': '2026-12-01', 'weightKg': 60}, {'on': '2026-12-08', 'weightKg': 75}, {'on': '2026-12-15', 'weightKg': 70}],
    });
    const none = PlanExerciseTrendModel(identity: 'x', name: 'X');

    expect((trend.first, trend.best, trend.latest), (60, 75, 70));
    expect((trend.displayName(true), trend.displayName(false), none.displayName(true)), ('سكوات', 'Squat', 'X'));
    expect((none.first, none.best, none.latest), (null, null, null));
  });

  test('a finished workout shows its own day, week and date, and whether it was a session with the coach', () {
    final workout = PlanWorkoutModel.fromJson(const {
      'id': 'w1',
      'clientId': 'c1',
      'dayKey': 'd2',
      'dayTitle': 'Push',
      'dayTitleAr': 'دفع',
      'week': 3,
      'completedOn': '2026-12-20',
      'setsDone': 12,
      'source': 'CoachSession',
      'isVoided': true,
    });
    expect((workout.id, workout.clientId, workout.dayKey), ('w1', 'c1', 'd2'));
    expect((workout.week, workout.completedOn, workout.setsDone), (3, DateTime(2026, 12, 20), 12));
    expect((workout.fromCoachSession, workout.isVoided), (true, true));
    expect((workout.displayTitle(true), workout.displayTitle(false)), ('دفع', 'Push'));

    final old = PlanWorkoutModel.fromJson(const {'dayTitle': 'Push', 'dayTitleAr': ''});
    expect((old.week, old.setsDone, old.fromCoachSession, old.isVoided), (1, 0, false, false));
    expect(old.displayTitle(true), 'Push', reason: 'an empty Arabic title falls back to the one there is');
  });
}

void _wordsTests() {
  test('the first-month challenge: how far, what is won, and when the card goes away', () {
    ChallengeStatusModel at(int count, {String status = ChallengeStatusModel.active, String? delivered, String en = 'Free shake'}) =>
        ChallengeStatusModel.fromJson({
          'status': status,
          'count': count,
          'target': 8,
          'rewardTextAr': 'مشروب هدية',
          'rewardTextEn': en,
          'deliveredAt': delivered,
        });
    expect([0, 2, 8, 9].map((n) => at(n).fraction), [0, 0.25, 1, 1]);
    expect(ChallengeStatusModel.fromJson(const {}).fraction, 0, reason: 'no target set');
    expect((at(1).reward(true), at(1).reward(false), at(1, en: '').reward(false)), ('مشروب هدية', 'Free shake', 'مشروب هدية'));
    expect(at(8, status: ChallengeStatusModel.reached).isWorthShowing, isTrue);
    expect(at(8, status: ChallengeStatusModel.reached, delivered: '2026-12-20').isWorthShowing, isFalse);
    expect(at(3, status: ChallengeStatusModel.ended).isWorthShowing, isFalse);
  });

  test('rest and long times are read the way people say them', () {
    const s = PlanStrings(true);
    PlanExerciseModel run(int seconds) => PlanExerciseModel(key: 'e', name: 'Run', sets: 1, seconds: seconds);

    expect([0, 90, 180].map(s.rest), ['من غير راحة', 'راحة 90 ث', 'راحة 3 دقايق']);
    expect([45, 90, 600, 1200].map((n) => s.prescription(run(n))), ['1 × 45 ث', '1 × 90 ث', '1 × 10 دقايق', '1 × 20 دقيقة']);
    expect(const PlanStrings(false).prescription(run(600)), '1 × 10 min');
  });
}

void main() {
  _clientPlanTests();
  _planEditingTests();
  _historyTests();
  _wordsTests();
}
