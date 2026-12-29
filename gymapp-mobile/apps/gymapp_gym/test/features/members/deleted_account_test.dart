import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/members/presentation/screens/add_member_screen.dart';
import 'package:gymapp_gym/features/members/presentation/screens/member_detail_screen.dart';
import 'package:gymapp_gym/features/members/presentation/screens/member_list_screen.dart';
import 'package:gymapp_gym/features/members/presentation/widgets/deleted_account.dart';
import 'package:gymapp_gym/features/members/presentation/widgets/member_picker.dart';

import '../../helpers/desk_server.dart';
import '../../helpers/phone.dart';
import '../../integration/helpers/test_api_client.dart';

const _member = MemberId('m-1');

DeskServer _server({String email = 'mona@gym.eg', List<Map<String, Object?>> packages = const []}) => DeskServer()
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
  ..answersGet(ApiEndpoints.sessionPackages, packages);

const _page = MemberDetailScreen(memberId: 'm-1');
final _newAccount = find.byKey(const Key('member_new_account'));

/// X-20: the page read «معلق» and still sold packages and gave passwords.
void main() {
  _sessionsLeftTests();

  testWidgets('a deleted account says so and offers no sale, password or edit', (tester) async {
    await _server().open(tester, _page);

    expect(find.text('الحساب ده اتمسح'), findsOneWidget);
    expect(find.byKey(const ValueKey('member-assign-package')), findsNothing);
    expect(find.byKey(const Key('member_edit')), findsNothing);
    expect(find.textContaining('كلمة مرور'), findsNothing);
    expect(find.textContaining('1001234567'), findsNothing, reason: 'nobody is reached on a deleted account');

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

/// A-10: with paid sessions left the desk has to reach the owner of the account, cancel what is left and
/// give the money back; the notice about it opened nothing and the member was nowhere to be found.
void _sessionsLeftTests() {
  Map<String, Object?> package(int left) => {
        'id': 'pkg-1', 'memberId': 'm-1', 'trainerId': 't-1', 'trainerName': 'عمر عادل', 'name': 'PT 10',
        'totalSessions': 10, 'usedSessions': 3, 'remainingSessions': left, 'status': left > 0 ? 'Active' : 'Cancelled',
        'totalPrice': 3000, 'paidAmount': 3000, 'amountDue': left > 0 ? 3000 : 900, 'takenValue': 900, 'moneyState': 'Paid',
        'assignedAt': '2026-12-01T10:00:00Z',
      };
  final phone = find.textContaining('1001234567');

  testWidgets('says what is left and how to reach them, and the rest can be cancelled; nothing is sold', (tester) async {
    await _server(packages: [package(7)]).open(tester, _page);

    expect(find.textContaining('باقي 7 حصص على الحساب ده'), findsOneWidget);
    expect(phone, findsOneWidget);
    expect(find.text('واتساب'), findsOneWidget);
    expect(find.byKey(const ValueKey('wrong-sale-pkg-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('member-assign-package')), findsNothing);
  });

  testWidgets('cancelled, but his money is still with the gym: he can still be called', (tester) async {
    await _server(packages: [package(0)]).open(tester, _page);
    expect(phone, findsOneWidget);
    expect(find.textContaining('حصص على الحساب ده'), findsNothing);
  });

  testWidgets('a sale cannot start on the account from the search either', (tester) async {
    final picked = <UserModel?>[];
    final server = DeskServer()
      ..answersGet(ApiEndpoints.gymMembers(kGym), {
        'items': [
          {'memberId': 'm-1', 'firstName': 'منى', 'lastName': 'علي', 'email': 'mona@gym.eg', 'role': 'trainee', 'status': 'Deleted'},
        ],
        'totalCount': 1,
      });
    await server.open(tester, Scaffold(body: MemberPicker(selected: null, onChanged: picked.add, isArabic: true)));
    await tester.enterText(find.byKey(const ValueKey('member-search')), 'منى');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('الحساب اتمسح'), findsOneWidget);
    await tester.tap(find.text('منى علي'));
    expect(picked, isEmpty);
  });
}
