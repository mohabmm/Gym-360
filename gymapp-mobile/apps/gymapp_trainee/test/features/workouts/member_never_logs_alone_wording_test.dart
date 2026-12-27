import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/home/presentation/widgets/weekly_activity_chart.dart';
import 'package:gymapp_trainee/features/plan/presentation/trainee_plan_strings.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/providers/scheduling_providers.dart';
import 'package:gymapp_trainee/features/workouts/presentation/providers/workouts_providers.dart';
import 'package:gymapp_trainee/features/workouts/presentation/screens/exercise_library_screen.dart';
import 'package:gymapp_trainee/features/workouts/presentation/screens/workout_history_screen.dart';

import '../../phone/phone_harness.dart';

/// Product rule: the member only looks at what the coach planned and logged. No wording may
/// tell them to log, start or do a workout on their own.
void main() {
  // Every place that shows the member an empty list of sessions.
  final emptyPlaces = <String, Widget>{
    'the workout history': const WorkoutHistoryScreen(),
    'the exercise library': const ExerciseLibraryScreen(),
    'the week chart on home': const Scaffold(body: WeeklyActivityChart()),
  };
  final wording = {
    'ar': ('مدربك هو اللي بيسجّل حصصك، ونتايجها هتظهر هنا.', ['ابدأ', 'لتبدأ', 'تماريناتك اليومية', 'سجّل أول', 'سجل تمرينك']),
    'en': ('Your coach logs your sessions. The results show up here.', ['Start logging', 'Log your', 'start tracking']),
  };
  for (final MapEntry(key: place, value: screen) in emptyPlaces.entries) {
    for (final MapEntry(key: locale, value: (says, never)) in wording.entries) {
      testWidgets('$place, empty, says the coach logs the sessions, never "log your workout" ($locale)', (tester) async {
        await PhoneScene(screen, locale: Locale(locale), textScale: 1, overrides: [
          workoutLogsProvider.overrideWith((ref) async => const <WorkoutLogModel>[]),
          workoutAssignmentsProvider.overrideWith((ref) async => const []),
          exerciseLibraryProvider.overrideWith((ref) async => const []),
          mySessionsAllProvider.overrideWith((ref) async => const <SessionModel>[]),
        ]).show(tester, const Phone('tall', Size(800, 2000)));

        expect(find.text(says), findsOneWidget);
        for (final words in never) {
          expect(find.textContaining(words), findsNothing, reason: words);
        }
      });
    }
  }

  test("the home plan card is titled as the next session with the coach, not as today's workout", () {
    const ar = TraineePlanStrings(true);
    const en = TraineePlanStrings(false);

    expect(ar.nextWithCoach, 'حصتك الجاية مع الكابتن');
    expect(en.nextWithCoach, 'Your next session with your coach');
    for (final line in [ar.nextWithCoach, ar.doneToday, en.nextWithCoach, en.doneToday]) {
      expect(line, isNot(anyOf(contains('تمرين النهارده'), contains("Today's workout"))));
    }
  });
}
