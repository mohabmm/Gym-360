import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../../helpers/desk_app.dart';
import '../../helpers/gym_answers.dart';
import '../../integration/helpers/test_api_client.dart';

const _payments = ApiEndpoints.payments;
final _memberPayments = ApiEndpoints.billingMemberPayments(const MemberId(kMemberId));

extension on DeskApp {
  /// Opens the page from the home page and finds the member by name.
  Future<void> openAndPickMember(WidgetTester tester) async {
    await open();
    await push(RoutePaths.recordPayment);
    await tester.enterText(find.byKey(const ValueKey('member-search')), 'منى');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));
    await tapText('منى علي');
  }

  Future<void> typeAmount(WidgetTester tester, String amount) => tester.enterText(find.byType(TextFormField).last, amount);

  Future<void> save() => tap(find.widgetWithText(AppButton, 'تسجيل الدفع'));

  Future<void> chooseIn<T>(String current) => tap(find.widgetWithText(DropdownButtonFormField<T>, current));

  List<Object?> get paymentsSent => [
        for (final r in server.api.adapter.recorded)
          if (r.method == 'POST' && r.path == _payments) r.body,
      ];
}

void main() {
  useDeskPhone();
  _savedTests();
  _existingPackageTests();
  _notSentTests();
  _failureTests();
}

void _savedTests() {
  testWidgets("a member's payment is recorded with the amount as typed in Arabic, and the desk is back where it was", (tester) async {
    final app = DeskApp(tester)..server.accepts(_payments);
    await app.openAndPickMember(tester);
    await app.typeAmount(tester, '١٬٨٠٠');
    await app.tapText('بطاقة');
    await app.save();

    expect(app.paymentsSent, [
      {'gymId': kGymId, 'memberId': kMemberId, 'amount': 1800.0, 'paymentMethod': 'Card', 'purpose': 'Membership'},
    ]);
    expect(find.text('تم تسجيل الدفع'), findsOneWidget);
    expect(app.address, RoutePaths.dashboard);
    await app.close();
  });

  testWidgets('a payment for sessions names the approved coach and how many', (tester) async {
    final app = DeskApp(tester)..server.accepts(_payments);
    app.server.answersGet(ApiEndpoints.gymTrainers(kGym), [
      coachJson(app.words),
      {...coachJson(app.words), 'trainerId': 'coach-new', 'status': 'Pending', 'firstName': 'طارق'},
    ]);
    await app.openAndPickMember(tester);
    await app.typeAmount(tester, '1200');
    await app.tapText('باقة حصص');
    await app.tapText('باقة جديدة');
    await app.chooseIn<String>('المدرب');
    expect(find.text('طارق سعيد'), findsNothing, reason: 'not approved yet');
    await app.tapText('عمر سعيد');
    await app.chooseIn<int>('عدد الحصص');
    await app.tapText('12 حصة');
    await app.save();

    expect(app.paymentsSent.single, {
      'gymId': kGymId,
      'memberId': kMemberId,
      'amount': 1200.0,
      'paymentMethod': 'Cash',
      'purpose': 'SessionPackage',
      'trainerId': kCoachId,
      'sessionCount': 12,
    });
    await app.close();
  });
}

// A member paying for the package they already have was given a second one with it.
void _existingPackageTests() {
  testWidgets('money for the package a member already has is recorded on it, with no new sessions', (tester) async {
    final app = DeskApp(tester)..server.accepts(_payments);
    await app.openAndPickMember(tester);
    await app.typeAmount(tester, '900');
    await app.tapText('باقة حصص');
    expect(find.widgetWithText(DropdownButtonFormField<String>, 'المدرب'), findsNothing);
    await app.save();
    expect(find.text('اختر الدفعة دي لأنهي باقة'), findsOneWidget);
    expect(app.paymentsSent, isEmpty);

    await app.messageGone();
    await app.tap(find.textContaining('باقي 3 حصص'));
    await app.save();

    expect(app.paymentsSent.single, {
      'gymId': kGymId, 'memberId': kMemberId, 'amount': 900.0, 'paymentMethod': 'Cash', 'purpose': 'SessionPackage', 'referenceId': 'pkg-1',
    });
    await app.close();
  });

  testWidgets('a package used up before it was paid can still be paid, and free sessions are not offered', (tester) async {
    final app = DeskApp(tester)..server.accepts(_payments);
    app.server.answersGet(ApiEndpoints.sessionPackages, [
      {...packageJson(app.words), 'id': 'pkg-done', 'remainingSessions': 0, 'status': 'Exhausted'},
      {...packageJson(app.words), 'id': 'pkg-free', 'totalPrice': 0},
    ]);
    await app.openAndPickMember(tester);
    await app.typeAmount(tester, '900');
    await app.tapText('باقة حصص');
    expect(find.byType(ChoiceChip), findsNWidgets(4 + 3 + 2), reason: 'ways to pay, kinds, then this package or a new one');
    await app.tap(find.textContaining('خلصت'));
    await app.save();

    expect((app.paymentsSent.single! as Map)['referenceId'], 'pkg-done');
    await app.close();
  });
}

void _notSentTests() {
  testWidgets('without a member, an amount or the coach of a package nothing is sent, and the page says what is missing', (tester) async {
    final app = DeskApp(tester)..server.accepts(_payments);
    await app.open(RoutePaths.recordPayment);
    await app.save();
    expect(find.text('مطلوب'), findsOneWidget);
    await app.typeAmount(tester, '0');
    await app.save();
    expect(find.text('يجب أن يكون المبلغ أكبر من صفر'), findsOneWidget);
    await app.typeAmount(tester, '0.5');
    await app.save();
    expect(find.text('اختر العضو أولاً'), findsOneWidget);
    await app.close();

    final package = DeskApp(tester)..server.accepts(_payments);
    await package.openAndPickMember(tester);
    await package.typeAmount(tester, '100');
    await package.tapText('باقة حصص');
    await package.tapText('باقة جديدة');
    await package.save();
    expect(find.text('اختر المدرب لباقة الحصص'), findsOneWidget);
    expect([...app.paymentsSent, ...package.paymentsSent], isEmpty);
    await package.close();
  });
}

void _failureTests() {
  testWidgets('a refused payment says why, keeps the form and can be sent again', (tester) async {
    final app = DeskApp(tester)..server.refusesPost(_payments, 403, 'FORBIDDEN');
    await app.openAndPickMember(tester);
    await app.typeAmount(tester, '100');
    await app.save();
    expect(find.text('ليس لديك صلاحية لتنفيذ هذا الإجراء.'), findsOneWidget);
    expect(find.text('تم تسجيل الدفع'), findsNothing);
    expect(app.address, RoutePaths.recordPayment);

    app.server.api.adapter.instead(_payments).post(null);
    await app.messageGone();
    await app.save();
    expect(app.paymentsSent, hasLength(2));
    expect(app.address, RoutePaths.dashboard);
    await app.close();
  });

  // The desk pressed "record" again after "no internet": the gym had two payments for one.
  testWidgets('a payment that was saved although its answer was lost is not recorded a second time', (tester) async {
    final app = DeskApp(tester);
    final api = app.server.api.adapter;
    api.onPost(_payments, respond: (request) {
      api.instead(_memberPayments).get([paymentJson(app.words), {...paymentJson(app.words), 'id': 'pay-new'}]);
      api.instead(_memberPayments).refuseGet(503, 'DOWN');
      throw DioException(requestOptions: RequestOptions(path: request.path), type: DioExceptionType.receiveTimeout);
    });
    await app.openAndPickMember(tester);
    await app.typeAmount(tester, '1800');
    await app.save();
    expect(find.text('تم تسجيل الدفع'), findsNothing);
    expect(app.address, RoutePaths.recordPayment);

    await app.messageGone();
    // The network is back: the member's payments can be read again.
    api.instead(_memberPayments).get([paymentJson(app.words), {...paymentJson(app.words), 'id': 'pay-new'}]);
    await app.save();

    expect(app.paymentsSent, hasLength(1));
    expect(find.text('الدفعة اتسجلت من المحاولة اللي فاتت، ومتسجلتش مرة تانية.'), findsOneWidget);
    expect(app.address, RoutePaths.dashboard);
    await app.close();
  });
}
