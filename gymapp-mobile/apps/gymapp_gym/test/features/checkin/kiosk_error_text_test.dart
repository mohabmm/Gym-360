import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_gym/features/checkin/presentation/screens/check_in_kiosk_screen.dart';

/// The kiosk told frozen members their membership had expired.
void main() {
  const frozen = "The member's membership is frozen and cannot check in.";

  test('a frozen member is told the membership is frozen, not expired', () {
    expect(kioskErrorText(frozen, true), 'العضوية متجمدة، كلّم الاستقبال');
    expect(kioskErrorText(frozen, false), 'Membership is frozen. Please see the front desk.');
    expect(kioskErrorText('Gyms.MemberFrozen', true), 'العضوية متجمدة، كلّم الاستقبال');
  });

  test('the other refusals keep their wording', () {
    expect(kioskErrorText('The membership has expired.', true), 'العضوية منتهية');
    expect(kioskErrorText('A check-in already exists for this member today.', false), 'Already checked in today');
    expect(kioskErrorText('not a member of this gym', true), 'هذا الشخص ليس عضوا في الصالة');
    expect(kioskErrorText('boom', true), 'رقم غير صحيح او حدث خطأ');
    expect(kioskErrorText('boom', false), 'boom');
  });
}
