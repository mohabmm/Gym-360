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
    final saved = await _saveTyped(tester, ExerciseDraft(name: 'Squat', reps: '12'), ('Reps (e.g. 8-10)', '8-10'));

    expect(saved?.reps, '8-10');
  });

  // "-5" was kept, and the client read "3 × -5" in the plan.
  for (final typed in ['-5', '8-', '0', '12,,8']) {
    testWidgets('reps of "$typed" are not taken, and the field says what to write', (tester) async {
      expect(await _saveTyped(tester, ExerciseDraft(name: 'Squat', reps: '12'), ('Reps (e.g. 8-10)', typed)), isNull);
      expect(find.text('A number or a range, like 10 or 8-12'), findsOneWidget);
    });
  }

  test('a plan that already says "max" can still be edited and saved', () {
    expect(ExerciseDraft(name: 'Push-up', reps: 'max').isValid, isTrue);
  });

  testWidgets('seconds typed on an Arabic keyboard (٠-٩) are saved, not dropped', (tester) async {
    final saved = await _saveTyped(tester, ExerciseDraft(name: 'Plank', seconds: 30), ('Time (seconds)', '٤٥'));

    expect(saved?.seconds, 45);
  });

  /// Every exercise of a superset, a warm-up or a run told the client to rest for a minute:
  /// the shortest rest to choose was 30 seconds.
  testWidgets('an exercise with no rest after it, as in a superset, can be written', (tester) async {
    final saved = await _saveAfter(tester, ExerciseDraft(name: 'Cable fly'), () => tester.tap(find.text('No rest')));

    expect(saved?.restSeconds, 0);
  });

  group('what the server would refuse is stopped in the sheet:', _limitTests);
}

/// Opens the sheet on [exercise], types [text] in the field labelled [label] and saves.
Future<ExerciseDraft?> _saveTyped(WidgetTester tester, ExerciseDraft exercise, (String label, String text) typed) =>
    _saveAfter(tester, exercise, () => tester.enterText(find.widgetWithText(TextFormField, typed.$1), typed.$2));

/// Opens the sheet on [exercise], does [change] and saves.
Future<ExerciseDraft?> _saveAfter(WidgetTester tester, ExerciseDraft exercise, Future<void> Function() change) async {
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
          onPressed: () async => saved = await showPlanExerciseSheet(context, initial: exercise),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();

  await change();
  await tester.pump();
  await tester.tap(find.text('Done'));
  await tester.pumpAndSettle();
  return saved;
}

void _limitTests() {
  // One link without "https://", or a note too long, made the server refuse the whole plan with
  // "Couldn't save. Try again." and nothing to say which exercise.
  for (final (pasted, kept) in [
    ('youtube.com/watch?v=abc', 'https://youtube.com/watch?v=abc'),
    ('شوف دي https://youtu.be/abc?si=1 حلوة', 'https://youtu.be/abc?si=1'),
    ('  ', null),
  ]) {
    testWidgets('a video pasted as "$pasted" is kept as a link the plan can save', (tester) async {
      final saved = await _saveTyped(tester, ExerciseDraft(name: 'Squat'), ('How-to video link (optional)', pasted));
      expect(saved!.toModel().videoUrl, kept);
    });
  }

  testWidgets('words in place of the video link are pointed out on the field', (tester) async {
    final saved = await _saveTyped(tester, ExerciseDraft(name: 'Squat'), ('How-to video link (optional)', 'later'));
    expect(saved, isNull, reason: 'the sheet stays open');
    expect(find.text('Paste a link, or leave it empty'), findsOneWidget);
  });

  testWidgets('a note stops at the length the server keeps', (tester) async {
    final saved = await _saveTyped(tester, ExerciseDraft(name: 'Squat'), ('Notes for the trainee', 'ن' * 600));
    expect(saved!.notes, hasLength(500));
  });

  for (final time in ['0', '9999']) {
    testWidgets('a time of $time seconds is not taken', (tester) async {
      expect(await _saveTyped(tester, ExerciseDraft(name: 'Plank', seconds: 30), ('Time (seconds)', time)), isNull);
    });
  }
}
