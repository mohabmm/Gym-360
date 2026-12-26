import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/plan/presentation/trainee_plan_strings.dart';
import 'package:gymapp_trainee/features/workouts/presentation/providers/workouts_providers.dart';
import 'package:gymapp_trainee/features/workouts/presentation/screens/workout_history_screen.dart';

/// Product rule: the member only looks at what the coach planned and logged. No wording may
/// tell them to log, start or do a workout on their own.
void main() {
  final emptyHistory = {
    'ar': ('مدربك هو اللي بيسجّل حصصك، ونتايجها هتظهر هنا.', ['ابدأ', 'تماريناتك اليومية']),
    'en': ('Your coach logs your sessions. The results show up here.', ['Start logging']),
  };
  for (final MapEntry(key: locale, value: (says, never)) in emptyHistory.entries) {
    testWidgets('an empty history says the coach logs the sessions, never "start logging" ($locale)', (tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [workoutLogsProvider.overrideWith((ref) async => const <WorkoutLogModel>[])],
        child: MaterialApp(
          locale: Locale(locale),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const WorkoutHistoryScreen(),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text(says), findsOneWidget);
      for (final words in never) {
        expect(find.textContaining(words), findsNothing, reason: words);
      }
    });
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
