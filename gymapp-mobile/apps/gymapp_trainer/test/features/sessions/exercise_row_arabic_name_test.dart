import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/exercise_row_editor.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/session_exercises_draft.dart';

ExerciseRowDraft _planned() =>
    ExerciseRowDraft.fromPlan(const PlanExerciseModel(name: 'Goblet Squat', nameAr: 'سكوات الكأس', sets: 3, reps: '10'));

Future<void> _show(WidgetTester tester, ExerciseRowDraft draft, {bool isArabic = true}) => tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          body: SingleChildScrollView(
            child: ExerciseRowEditor(draft: draft, isArabic: isArabic, onChanged: () {}, onRemove: () {}),
          ),
        ),
      ),
    ));

/// The plan shows «سكوات الكأس»; recording the session showed the coach "Goblet Squat".
void main() {
  testWidgets('a planned exercise is recorded under the Arabic name the plan shows', (tester) async {
    await _show(tester, _planned());

    expect(find.widgetWithText(TextField, 'سكوات الكأس'), findsOneWidget);
    expect(find.text('Goblet Squat'), findsNothing);
  });

  testWidgets('an English app keeps the English name', (tester) async {
    await _show(tester, _planned(), isArabic: false);

    expect(find.widgetWithText(TextField, 'Goblet Squat'), findsOneWidget);
  });

  testWidgets('touching the Arabic name and putting it back keeps the exercise joined to its history', (tester) async {
    final draft = _planned();
    await _show(tester, draft);
    final name = find.widgetWithText(TextField, 'سكوات الكأس');

    await tester.enterText(name, 'سكوات الكأس بالدمبل');
    expect(draft.name, 'سكوات الكأس بالدمبل');

    await tester.enterText(find.widgetWithText(TextField, 'سكوات الكأس بالدمبل'), 'سكوات الكأس');
    expect(draft.name, 'Goblet Squat');
  });

  test('what is missing is said of the Arabic name', () {
    final draft = _planned()..sets.first.reps = '';

    expect(exerciseIssueMessage(draft, isArabic: true), contains('«سكوات الكأس»'));
  });
}
