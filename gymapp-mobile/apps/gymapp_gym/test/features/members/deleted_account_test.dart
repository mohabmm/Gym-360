import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/members/presentation/screens/add_member_screen.dart';
import 'package:gymapp_gym/features/members/presentation/screens/member_detail_screen.dart';
import 'package:gymapp_gym/features/members/presentation/screens/member_list_screen.dart';
import 'package:gymapp_gym/features/members/presentation/widgets/deleted_account.dart';

import '../../helpers/desk_server.dart';
import '../../helpers/phone.dart';
import '../../integration/helpers/test_api_client.dart';

const _member = MemberId('m-1');

DeskServer _server({String email = 'mona@gym.eg'}) => DeskServer()
  ..answersGet(ApiEndpoints.gymMemberById(kGym, _member), {
    'memberId': 'm-1',
    'firstName': 'منى',
    'lastName': 'علي',
    'email': email,
    'phoneNumber': '+201001234567',
    'memberNumber': '1042',
    'role': 'trainee',
    'status': 'Deleted',
  })
  ..answersGet(ApiEndpoints.sessionPackages, const []);

const _page = MemberDetailScreen(memberId: 'm-1');
final _newAccount = find.byKey(const Key('member_new_account'));

/// X-20: the page read «معلق» and still sold packages and gave passwords.
void main() {
  testWidgets('a deleted account says so and offers no sale, password or edit', (tester) async {
    await _server().open(tester, _page);

    expect(find.text('الحساب ده اتمسح'), findsOneWidget);
    expect(find.byKey(const ValueKey('member-assign-package')), findsNothing);
    expect(find.byKey(const Key('member_edit')), findsNothing);
    expect(find.textContaining('كلمة مرور'), findsNothing);
    expect(find.text('+201001234567'), findsNothing, reason: 'nobody is reached on a deleted account');

    await tester.tap(_newAccount);
    await tester.pumpAndSettle();
    expect(find.text('opened /members/add'), findsOneWidget);
  });

  testWidgets('once there is a new account, a second one is not offered', (tester) async {
    await _server(email: 'deleted-0a1b@gymapp.local').open(tester, _page);

    expect(find.textContaining('اتعمل حساب جديد'), findsOneWidget);
    expect(_newAccount, findsNothing);
  });

  testWidgets('the new account starts with the same name, phone and email', (tester) async {
    const start = NewMemberStart(firstName: 'منى', lastName: 'علي', phone: '+201001234567', email: 'mona@gym.eg');
    await DeskServer().open(tester, const AddMemberScreen(start: start));

    for (final known in ['منى', 'علي', '+201001234567', 'mona@gym.eg']) {
      expect(find.widgetWithText(TextFormField, known), findsOneWidget, reason: known);
    }
  });

  testWidgets('with the coach still to pick, the button brings the desk to that box', (tester) async {
    const start = NewMemberStart(firstName: 'منى', lastName: 'علي', phone: '+201001234567', email: 'mona@gym.eg');
    final server = DeskServer()
      ..device = const PhoneSetup(size: Size(390, 700), textScale: 1)
      ..answersGet(ApiEndpoints.gymTrainers(kGym), [
        {'trainerId': 't-1', 'firstName': 'عمر', 'lastName': 'عادل', 'status': 'Approved'},
      ]);
    await server.open(tester, const AddMemberScreen(start: start));
    expect(find.text('اختر المدرب').hitTestable(), findsNothing, reason: 'below what the phone shows');

    await tester.tap(find.text('إضافة العضو'));
    await tester.pumpAndSettle();

    expect(find.text('اختر المدرب').hitTestable(), findsWidgets);
  });

  test('the list names a deleted account, not a pending one', () {
    expect(memberStatusLabel('Deleted', isArabic: true).$1, 'الحساب اتمسح');
    expect(memberStatusLabel('Deleted', isArabic: false).$1, 'Account deleted');
  });
}
