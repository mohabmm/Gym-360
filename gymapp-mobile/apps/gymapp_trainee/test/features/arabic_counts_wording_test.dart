import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/plan/presentation/trainee_plan_strings.dart';
import 'package:gymapp_trainee/features/progress/presentation/screens/progress_dashboard_screen.dart';

PlanDayModel _dayWith(int exercises) => PlanDayModel(
      key: 'a',
      title: 'Day A',
      exercises: [for (var i = 0; i < exercises; i++) PlanExerciseModel(key: 'e$i', name: 'Lift $i')],
    );

/// Arabic nouns change with the count: one, two, 3–10 and 11 and up each read differently.
void main() {
  const ar = TraineePlanStrings(true);

  final exerciseCounts = {1: 'تمرين واحد', 2: 'تمرينين', 5: '5 تمارين', 12: '12 تمرين'};
  for (final MapEntry(key: n, value: says) in exerciseCounts.entries) {
    test('a plan day with $n exercises reads «$says»', () {
      expect(ar.exerciseCount(_dayWith(n)), says);
    });
  }

  final streaks = {1: 'يوم واحد', 2: 'يومين', 7: '7 أيام', 30: '30 يوم'};
  for (final MapEntry(key: n, value: says) in streaks.entries) {
    test('a streak of $n reads «$says», and in English with the right plural', () {
      expect(streakDays(n, isArabic: true), says);
      expect(streakDays(n, isArabic: false), n == 1 ? '1 day' : '$n days');
    });
  }
}
