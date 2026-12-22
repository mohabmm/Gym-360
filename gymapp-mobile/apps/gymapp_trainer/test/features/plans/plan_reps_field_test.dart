import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/plans/data/plan_draft.dart';
import 'package:gymapp_trainer/features/plans/presentation/plan_exercise_sheet.dart';
import 'package:gymapp_trainer/features/sessions/presentation/pt/exercises/exercise_inputs.dart';

/// The plan's reps field hints "e.g. 8-10" but only took digits, so a range could not be typed
/// and an existing "8-12" looked frozen.
void main() {
  String typed(TextInputFormatter f, String from, String to) =>
      f.formatEditUpdate(TextEditingValue(text: from), TextEditingValue(text: to)).text;

  test('plan reps take a number, a range or a per-set list; nothing else', () {
    const f = PlanRepsInputFormatter();
    expect(typed(f, '8', '8-'), '8-');
    expect(typed(f, '8-1', '8-10'), '8-10');
    expect(typed(f, '8-12', '8-1'), '8-1', reason: 'an existing range can be edited');
    expect(typed(f, '12,10', '12,10,8'), '12,10,8');
    expect(typed(f, '', '١٠،٨'), '10,8', reason: 'Arabic keyboard');
    expect(typed(f, '8', '8–12'), '8-12', reason: 'a typed en dash is a range');
    expect(typed(f, '8', '8x'), '8');
    expect(typed(f, '1' * 20, '1' * 21), '1' * 20, reason: 'the API keeps 20 characters');
  });

  test('a logged set still takes one whole number', () {
    const f = RepsInputFormatter();
    expect(typed(f, '8', '8-'), '8');
    expect(typed(f, '1', '12'), '12');
  });

  testWidgets('the plan exercise sheet saves a typed range', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    ExerciseDraft? saved;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                saved = await showPlanExerciseSheet(context, initial: ExerciseDraft(name: 'Squat', reps: '12')),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Reps (e.g. 8-10)'), '8-10');
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(saved?.reps, '8-10');
  });
}
