import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/members/presentation/screens/add_member_screen.dart';
import 'package:gymapp_gym/features/trainers/presentation/providers/trainers_provider.dart';

import '../../helpers/desk_fixtures.dart';
import '../../helpers/phone.dart';

/// An iPhone's home bar (34px) sits over the bottom of the screen.
const _homeBar = 34.0;

void main() {
  testWidgets('the add button stays above the phone home bar', (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: _homeBar);
    addTearDown(tester.view.resetPadding);

    await pumpOnPhone(tester, const AddMemberScreen(),
        overrides: [trainersProvider.overrideWith((ref) async => const [longCoach])],
        phone: const PhoneSetup(size: bigPhone, textScale: 1));

    final button = tester.getRect(find.widgetWithText(AppButton, 'إضافة العضو'));
    expect(button.bottom, lessThanOrEqualTo(bigPhone.height - _homeBar));
  });
}
