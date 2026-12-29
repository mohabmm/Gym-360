import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/members/presentation/screens/edit_member_screen.dart';
import 'package:gymapp_gym/features/staff/presentation/screens/add_staff_screen.dart';
import 'package:gymapp_gym/features/trainers/presentation/screens/pending_trainer_approval_screen.dart';

import '../helpers/desk_jobs.dart' show fillForm, tapAndSettle;
import '../helpers/desk_server.dart';
import '../integration/helpers/test_api_client.dart';

final _trainers = ApiEndpoints.gymTrainers(kGym);
final _createStaff = ApiEndpoints.gymStaffCreate(kGym);
final _member = ApiEndpoints.gymMemberById(kGym, const MemberId('m-1'));

void main() {
  _addStaffTests();
  _coachRequestTests();
  _editMemberTests();
}

void _addStaffTests() {
  testWidgets('the owner adds a manager: the role picked is sent, and the password the server made is shown to pass on', (tester) async {
    final server = DeskServer();
    server.api.adapter.onPost(_createStaff, respond: (_) => server.api.adapter.ok({'userId': 'u-9', 'initialPassword': 'from-server'}));
    await server.open(tester, const AddStaffScreen(), role: 'owner');
    await fillForm(tester, ['هبة', 'سمير', ' heba@gym.eg ', '01001234567']);
    await tester.tap(find.text('مدير'));
    await tester.pump();
    await tapAndSettle(tester, find.text('إضافة الموظف'));

    final sent = server.api.requestWhere(path: _createStaff).bodyAsMap!;
    expect((sent['firstName'], sent['lastName'], sent['email'], sent['phone']), ('هبة', 'سمير', 'heba@gym.eg', '01001234567'));
    expect(sent['staffSubRole'], AppConstants.roleManager);
    expect(sent.containsKey('password'), isFalse, reason: 'nobody makes one up at the desk');
    for (final text in ['تمت إضافة الموظف', 'heba@gym.eg', 'كلمة المرور: from-server', 'انسخها أو ابعتها دلوقتي. لو ضاعت، المالك يقدر يعمل واحدة جديدة من صفحة الموظفين.']) {
      expect(find.text(text), findsWidgets, reason: text);
    }
  });

  testWidgets('somebody who was staff at another gym keeps their password, and none is shown', (tester) async {
    final server = DeskServer();
    server.api.adapter.onPost(_createStaff, respond: (_) => server.api.adapter.ok({'userId': 'u-9', 'initialPassword': null}));
    await server.open(tester, const AddStaffScreen(), role: 'owner');
    await fillForm(tester, ['هبة', 'سمير', 'heba@gym.eg', '01001234567']);
    await tapAndSettle(tester, find.text('إضافة الموظف'));

    expect(find.text('عنده حساب من قبل، هيدخل بكلمة المرور القديمة بتاعته. لو ناسيها، المالك يقدر يعمل واحدة جديدة من صفحة الموظفين.'), findsOneWidget);
  });

  testWidgets('without a pick the new account is reception, the role that can do least', (tester) async {
    final server = DeskServer()..accepts(_createStaff);
    await server.open(tester, const AddStaffScreen(), role: 'owner');
    await fillForm(tester, ['هبة', 'سمير', 'heba@gym.eg', '01001234567']);
    await tapAndSettle(tester, find.text('إضافة الموظف'));

    expect(server.api.requestWhere(path: _createStaff).bodyAsMap!['staffSubRole'], AppConstants.roleReceptionist);
  });

  testWidgets('a taken email keeps the form with the reason, and no login is shown', (tester) async {
    final server = DeskServer()..refusesPost(_createStaff, 409, 'User.Email.AlreadyExists');
    await server.open(tester, const AddStaffScreen(), role: 'owner');
    await fillForm(tester, ['هبة', 'سمير', 'heba@gym.eg', '01001234567']);
    await tapAndSettle(tester, find.text('إضافة الموظف'));

    expect(find.textContaining('الإيميل ده متسجل قبل كده'), findsOneWidget);
    expect(find.text('تمت إضافة الموظف'), findsNothing);
    expect(find.text('heba@gym.eg'), findsOneWidget);
  });

  testWidgets('a staff name of only spaces is not a name', (tester) async {
    final server = DeskServer()..accepts(_createStaff);
    await server.open(tester, const AddStaffScreen(), role: 'owner');
    await fillForm(tester, ['  ', ' ', 'heba@gym.eg', '01001234567']);
    await tapAndSettle(tester, find.text('إضافة الموظف'));

    expect(find.text('مطلوب'), findsNWidgets(2));
    expect(server.writes, isEmpty);
  });
}

void _coachRequestTests() {
  /// One coach waiting, until the desk answers.
  DeskServer server() {
    final server = DeskServer();
    var waiting = true;
    server.api.adapter.onGet(_trainers, respond: (_) => server.api.adapter.ok([
          if (waiting) {'trainerId': 't-1', 'firstName': 'عمر', 'lastName': 'سعيد', 'status': 'Pending'},
        ]));
    for (final answer in ['approve', 'reject']) {
      server.api.adapter.onPost('$_trainers/t-1/$answer', respond: (_) {
        waiting = false;
        return server.api.adapter.noContent();
      });
    }
    return server;
  }

  for (final (icon, answer) in const [(Icons.check_circle, 'approve'), (Icons.cancel, 'reject')]) {
    testWidgets('a coach request, $answer: that answer is sent and the request leaves the list', (tester) async {
      final desk = server();
      await desk.open(tester, const PendingTrainerApprovalScreen(), role: 'owner');
      await tester.tap(find.byIcon(icon));
      await tester.pumpAndSettle();

      expect(desk.writes, ['POST $_trainers/t-1/$answer']);
      expect(find.text('عمر سعيد'), findsNothing);
      expect(find.byKey(const ValueKey('registered-coach-contact')), findsOneWidget);
    });
  }

  testWidgets('a role that may not approve coaches sees the request without the two answers', (tester) async {
    await server().open(tester, const PendingTrainerApprovalScreen(), role: 'unknown');

    expect(find.text('عمر سعيد'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsNothing);
    expect(find.byIcon(Icons.cancel), findsNothing);
  });
}

void _editMemberTests() {
  DeskServer server() => DeskServer()
    ..answersGet(_member, {'memberId': 'm-1', 'firstName': 'منى', 'lastName': 'علي', 'email': 'mona@gym.eg', 'phoneNumber': '+201001234567', 'role': 'trainee'});

  /// Opens the form, types [first] over the first name and saves.
  Future<DeskServer> rename(WidgetTester tester, String first, {int status = 200, String code = ''}) async {
    final desk = server();
    desk.api.adapter.onPut(_member, respond: (_) => status < 300 ? desk.api.adapter.noContent() : desk.api.adapter.error(status, code: code));
    await desk.open(tester, const EditMemberScreen(memberId: 'm-1'));
    await tester.enterText(find.byType(TextFormField).first, first);
    await tapAndSettle(tester, find.text('حفظ التعديلات'));
    return desk;
  }

  testWidgets("editing starts from the member's own details and sends the new name with the same phone", (tester) async {
    final desk = await rename(tester, 'منة');

    expect(desk.api.requestWhere(method: 'PUT').bodyAsMap, {'firstName': 'منة', 'lastName': 'علي', 'name': 'منة علي', 'phone': '+201001234567'});
  });

  // Only spaces passed as a name: the server then took the last name as the first.
  testWidgets('a first name of only spaces is not a name', (tester) async {
    final desk = await rename(tester, '   ');

    expect(desk.writes, isEmpty);
    expect(find.text('مطلوب'), findsOneWidget);
  });

  testWidgets('a phone the server refuses is named, and the form stays', (tester) async {
    await rename(tester, 'منة', status: 400, code: 'User.InvalidPhoneNumber');

    expect(find.text('رقم الموبايل مش صحيح. اكتبه زي 01012345678.'), findsOneWidget);
    expect(find.byType(EditMemberScreen), findsOneWidget);
  });
}
