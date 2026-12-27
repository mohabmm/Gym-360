import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

void main() {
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
    final more = stats.plus(week: 1, month: 2);
    expect((more.thisWeek, more.weekTarget, more.thisMonth), (3, 3, 9));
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
}
