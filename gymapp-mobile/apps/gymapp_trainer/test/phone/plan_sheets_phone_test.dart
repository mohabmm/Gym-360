import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/plans/data/plan_draft.dart';
import 'package:gymapp_trainer/features/plans/presentation/plan_builder_header.dart';
import 'package:gymapp_trainer/features/plans/presentation/plan_exercise_sheet.dart';
import 'package:gymapp_trainer/features/plans/presentation/trainer_plan_strings.dart';

import 'phone_harness.dart';

const _keyboard = 300.0;

class _Opener extends StatelessWidget {
  const _Opener();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: TextButton(
          onPressed: () => showPlanExerciseSheet(context, initial: ExerciseDraft()..name = 'Squat'),
          child: const Text('open'),
        ),
      );
}

void main() {
  /// Before: the sheet read the keyboard height from the page behind it, which does not rebuild
  /// the sheet, so the notes, video link and "Done" stayed under the keyboard.
  testWidgets('the plan exercise sheet moves up when the keyboard opens', (tester) async {
    const phone = Phone.android;
    await pumpOnPhone(tester, const _Opener(), phone: phone);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final sheet = find.byType(FractionallySizedBox).first;
    expect(tester.getRect(sheet).bottom, phone.size.height);

    tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard);
    await tester.pumpAndSettle();

    expect(tester.getRect(sheet).bottom, closeTo(phone.size.height - _keyboard, 0.5));
    expect(tester.takeException(), isNull);
  });

  /// Before: the plan length stepper reused the sets stepper and was labelled "Sets".
  testWidgets('the plan length stepper counts weeks, not sets', (tester) async {
    final header = PlanBuilderHeader(
      draft: PlanDraft.blank(),
      strings: const TrainerPlanStrings(true),
      week: 0,
      onWeek: (_) {},
      onChanged: () {},
    );
    await pumpOnPhone(tester, Scaffold(body: SingleChildScrollView(child: header)));

    expect(tester.takeException(), isNull);
    expect(find.text('عدد الأسابيع'), findsOneWidget);
    expect(find.text('المجموعات'), findsNothing);
  });
}
