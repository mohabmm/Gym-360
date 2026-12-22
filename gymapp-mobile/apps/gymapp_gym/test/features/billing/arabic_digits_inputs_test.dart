import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/billing/presentation/screens/record_payment_screen.dart';
import 'package:gymapp_gym/features/members/presentation/widgets/assign_trainer_form.dart';

/// An Arabic keyboard types ١٢ and ١٨٠٠. The session count, the price and the payment amount
/// refused them (only the package form accepted them).
void main() {
  test('session count and price read Arabic-Indic digits', () {
    expect(validateSessionCount('١٢', isTrial: false, isArabic: true), isNull);
    expect(validateSessionCount('٢١', isTrial: true, isArabic: true), isNotNull, reason: 'a trial is 1 to 20');
    expect(validatePrice('١٨٠٠', isArabic: true), isNull);
    expect(validatePrice('abc', isArabic: true), isNotNull);

    final draft = AssignTrainerDraft()
      ..trainerId = 't1'
      ..sessions.text = '١٢'
      ..price.text = '١٬٨٠٠';
    addTearDown(draft.dispose);
    final body = quickAssignPayload((gymId: 'g1', memberId: 'm1', assignedBy: 'desk-1'), draft);
    expect(body['sessionCount'], 12);
    expect(body['totalPrice'], 1800);
  });

  test('payment amount reads Arabic-Indic digits and still rejects zero and text', () {
    expect(validatePaymentAmount('٥٠٠', isArabic: true), isNull);
    expect(validatePaymentAmount('1,800', isArabic: false), isNull);
    expect(validatePaymentAmount('٠', isArabic: true), 'يجب أن يكون المبلغ أكبر من صفر');
    expect(validatePaymentAmount('abc', isArabic: false), 'Invalid amount');
    expect(validatePaymentAmount('', isArabic: true), 'مطلوب');
  });

  testWidgets('the sessions field keeps Arabic-Indic digits as they are typed', (tester) async {
    final draft = AssignTrainerDraft();
    addTearDown(draft.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Form(
          child: AssignTrainerFields(
            draft: draft,
            trainers: const [UserModel(id: 't1', email: 'c@gym.eg', firstName: 'Omar', lastName: 'Coach', role: 'trainer')],
            isArabic: true,
            onChanged: () {},
          ),
        ),
      ),
    ));

    await tester.enterText(find.byKey(const ValueKey('assign-sessions')), '١٢');

    expect(draft.sessions.text, '١٢');
    expect(draft.sessionCount, 12);
  });
}
