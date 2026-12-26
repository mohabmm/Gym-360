import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/workouts/presentation/providers/workouts_providers.dart';
import 'package:gymapp_trainee/features/workouts/presentation/screens/workout_preview_screen.dart';

final _workout = WorkoutModel(
  id: 'w1',
  name: 'Push day',
  nameAr: 'يوم دفع',
  exercises: [
    const WorkoutExerciseModel(
      exerciseId: 'e1',
      exercise: ExerciseModel(
        id: 'e1',
        name: 'Bench press',
        nameAr: 'بنش بريس',
        equipment: 'Barbell',
        category: 'Strength',
        scope: 'Global',
      ),
      orderIndex: 0,
      sets: 3,
      reps: '10',
      weight: 60,
    ),
    for (final (index, sets) in [(1, 1), (2, 2), (3, 12)])
      WorkoutExerciseModel(
        exerciseId: 'e$sets',
        exercise: ExerciseModel(id: 'e$sets', name: 'Plank $sets', equipment: 'None', category: 'Core', scope: 'Global'),
        orderIndex: index,
        sets: sets,
      ),
  ],
);

Future<void> _pump(WidgetTester tester, String locale) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [workoutDetailProvider('w1').overrideWith((ref) async => _workout)],
      child: MaterialApp(
        locale: Locale(locale),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const WorkoutPreviewScreen(workoutId: 'w1'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the coach workout read-only, with no way to start or log it', (tester) async {
    await _pump(tester, 'ar');

    expect(find.text('يوم دفع'), findsOneWidget);
    expect(find.text('بنش بريس'), findsOneWidget);
    // Every count in its own Arabic form: it used to be «مجموعات» for all of them.
    for (final sets in ['3 مجموعات', 'مجموعة واحدة', 'مجموعتين', '12 مجموعة']) {
      expect(find.textContaining(sets), findsOneWidget, reason: sets);
    }
    expect(find.textContaining('60 كجم'), findsOneWidget);
    expect(find.text('ابدأ'), findsNothing);
    expect(find.textContaining('سجل'), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('says in English that the coach logs it', (tester) async {
    await _pump(tester, 'en');

    expect(find.text('Push day'), findsOneWidget);
    expect(find.text('You do this workout with your coach, who logs it.'), findsOneWidget);
    expect(find.text('Start'), findsNothing);
    expect(find.textContaining('1 set'), findsOneWidget);
    expect(find.textContaining('1 sets'), findsNothing);
  });
}
