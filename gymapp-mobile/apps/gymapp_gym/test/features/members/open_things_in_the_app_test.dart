import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../../helpers/desk_app.dart';
import '../../helpers/gym_answers.dart';
import '../../integration/helpers/test_api_client.dart';

final _member = ApiEndpoints.gymMemberById(kGym, const MemberId(kMemberId));

Json _owed(GymWords w) => {...packageJson(w), 'totalPrice': 3000, 'paidAmount': 0, 'moneyState': 'NotPaid', 'remainingSessions': 8};

void main() {
  useDeskPhone();

  // D-42: the question said only "cannot be undone", about somebody with 8 sessions left and 3,000 to pay.
  testWidgets('removing a member says how many sessions are left and what is still to be paid', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    app.server.answersGet(ApiEndpoints.sessionPackages, [_owed(app.words)]);
    await app.open('/members/$kMemberId');
    await app.tapText('حذف العضو');

    final question = find.byType(AlertDialog);
    expect(find.descendant(of: question, matching: find.textContaining('باقي 8 حصص')), findsOneWidget);
    expect(find.descendant(of: question, matching: find.textContaining('3,000 ج.م')), findsOneWidget);
    await app.close();
  });

  testWidgets('what somebody who left still owes stays on the list, and opens their money', (tester) async {
    final app = DeskApp(tester);
    app.server
      ..answersGet(ApiEndpoints.sessionPackages, [{..._owed(app.words), 'memberLeft': true}]);
    await app.open(RoutePaths.activePackages);
    await app.tapText('عليهم فلوس');

    expect(app.server.api.adapter.recorded.any((r) => r.q('withLeft') == 'true'), isTrue);
    expect(find.text('مبقاش في الأعضاء'), findsOneWidget);
    await app.tap(find.byKey(const ValueKey('active-package-pkg-1')));
    expect(app.address, RoutePaths.activePackages, reason: 'their page is gone');
    expect(find.byType(BottomSheet), findsOneWidget);
    await app.close();
  });

  // D-24: «أحمد محمد» + «علي» came back as «أحمد» + «محمد علي».
  testWidgets('both names are saved as they were typed', (tester) async {
    final app = DeskApp(tester)..server.acceptsPut(_member);
    await app.open('/members/$kMemberId/edit');
    await tester.enterText(find.byType(TextField).at(0), 'أحمد محمد');
    await tester.enterText(find.byType(TextField).at(1), 'علي');
    await app.tapText('حفظ التعديلات');

    final sent = app.sent('PUT', _member).single!;
    expect((sent['firstName'], sent['lastName'], sent['name']), ('أحمد محمد', 'علي', 'أحمد محمد علي'));
    await app.close();
  });

  // D-47: «+20100555440» and «1» on the next line.
  testWidgets('with large letters a phone number stays in one piece on the chosen member', (tester) async {
    final app = DeskApp(tester);
    await app.start();
    tester.view.physicalSize = const Size(360, 1600);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await app.go('${RoutePaths.assignPackage}?memberId=$kMemberId');

    final phone = find.descendant(of: find.byKey(const ValueKey('selected-member')), matching: find.byType(PhoneText)).last;
    expect(tester.getSize(phone).height, lessThan(45), reason: 'one line');
    await app.close();
  });
}
