import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../../helpers/desk_app.dart';
import '../../helpers/gym_answers.dart';

const _package = SessionPackageId('pkg-1');
final _payments = ApiEndpoints.packagePayments(_package);
final _correct = ApiEndpoints.packagePaymentCorrect(_package, const PaymentId('pay-1'));
const _profile = '/members/$kMemberId';

/// What every gym has today: packages are sold, the income reports are off.
final _packagesOnly = {...everyDeskFeature}..remove(FeatureFlagKeys.gymFinance);

/// The desk of such a gym, where Mona owes 1,300 of 1,800 and paid 500 before.
DeskApp _desk(WidgetTester tester, {Json change = const {}, Json? payment, int answer = 204}) {
  final app = DeskApp(tester)..features = _packagesOnly;
  app.server
    ..answersGet(ApiEndpoints.sessionPackages, [{...packageJson(app.words), 'paidAmount': 500, 'moneyState': 'PartPaid', ...change}])
    ..answersGet(_payments, [{...packagePaymentJson(app.words), ...?payment}])
    ..accepts(_correct);
  answer == 204 ? app.server.accepts(_payments) : app.server.refusesPost(_payments, answer, 'x');
  return app;
}

extension on DeskApp {
  Future<void> openAccount([String page = _profile]) async {
    await open(page);
    await tap(find.byKey(const ValueKey('package-money-pkg-1')).first);
  }

  Future<void> receive() => tap(find.byKey(const ValueKey('receive-money')));
}

void main() {
  useDeskPhone();
  _receiveTests();
  _savedTests();
  _correctTests();
}

void _receiveTests() {
  testWidgets('she brings the rest: one button writes it down, for a gym without income reports too', (tester) async {
    final app = _desk(tester);
    await app.openAccount();
    expect(find.text('1,300 ج.م'), findsOneWidget, reason: 'what is left to pay is said first');
    await app.receive();

    final sent = app.sent('POST', _payments).single!;
    expect((sent['amount'], sent['paymentMethod'], sent['paidBefore']), (1300, 'Cash', 500));
    expect(sent['paymentId'], matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    await app.close();
  });

  testWidgets('a part typed on an Arabic keyboard is received', (tester) async {
    final app = _desk(tester);
    await app.openAccount();
    await tester.enterText(find.byKey(const ValueKey('received-amount')), '٣٠٠٫٥');
    await app.receive();
    expect(app.sent('POST', _payments).single!['amount'], 300.5);
    await app.close();
  });
  _mistakeTests();

  testWidgets('who still owes: the money is received from the list', (tester) async {
    final app = _desk(tester);
    await app.openAccount(RoutePaths.activePackages);
    await app.receive();
    expect(app.sent('POST', _payments), hasLength(1));
    await app.close();
  });

  testWidgets('free sessions have no account and nothing to receive', (tester) async {
    final app = _desk(tester, change: {'totalPrice': 0, 'paidAmount': 0, 'moneyState': 'Free'});
    await app.open(_profile);
    expect(find.text('من غير سعر (هدية)'), findsOneWidget);
    expect(find.byKey(const ValueKey('package-money-pkg-1')), findsNothing);
    await app.close();
  });
}

void _mistakeTests() {
  testWidgets('more than what is left is a typing mistake: it is said at the box and nothing is sent', (tester) async {
    final app = _desk(tester);
    await app.openAccount();
    await tester.enterText(find.byKey(const ValueKey('received-amount')), '13000');
    await app.receive();
    expect(find.text('الباقي 1,300 ج.م بس'), findsOneWidget);
    expect(app.sent('POST', _payments), isEmpty);
    await app.close();
  });

  // The server wrote it down and the answer was lost: pressing again must be the same money.
  testWidgets('pressing again after no answer sends the same money, and another amount is new money', (tester) async {
    final app = _desk(tester, answer: 503);
    await app.openAccount();
    await app.receive();
    expect(find.byKey(const ValueKey('receive-error')), findsOneWidget);
    await app.receive();
    await tester.enterText(find.byKey(const ValueKey('received-amount')), '200');
    await app.receive();

    final numbers = [for (final body in app.sent('POST', _payments)) body!['paymentId']];
    expect(numbers[1], numbers[0]);
    expect(numbers[2], isNot(numbers[0]));
    await app.close();
  });

  _tooLateTests();
}

/// Two people at the desk take money for the same package at the same moment: only one is written down.
void _tooLateTests() {
  Future<DeskApp> refused(WidgetTester tester, ({String code, int paid}) other) async {
    final app = _desk(tester);
    await app.openAccount();
    app.server.api.adapter.instead(_payments)
      ..postWith((_) => app.server.api.adapter.error(409, code: other.code, message: 'x'))
      ..get([packagePaymentJson(app.words), {...packagePaymentJson(app.words), 'id': 'pay-2', 'amount': other.paid}]);
    await app.receive();
    return app;
  }

  testWidgets('money a colleague took meanwhile: he is told his was not saved, with the fresh numbers', (tester) async {
    final app = await refused(tester, (code: 'Billing.PackageMoney.Conflict', paid: 1000));
    expect(find.text('حد تاني سجّل فلوس على الباقة دي دلوقتي، فالمبلغ اللي كتبته ما اتسجّلش. الباقي دلوقتي 300 ج.م.'), findsOneWidget);
    expect(tester.widget<TextFormField>(find.byKey(const ValueKey('received-amount'))).controller!.text, '300');
    await app.close();
  });

  testWidgets('a colleague took all the rest: paid in full now, and his own money is still said not to be saved', (tester) async {
    final app = await refused(tester, (code: 'Billing.PaidMoreThanOwed', paid: 1300));
    expect(find.text('مدفوعة بالكامل'), findsOneWidget);
    expect(find.text('حد تاني سجّل فلوس على الباقة دي دلوقتي، فالمبلغ اللي كتبته ما اتسجّلش. مفيش باقي على الباقة.'), findsOneWidget);
    expect(find.byKey(const ValueKey('receive-money')), findsNothing);
    await app.close();
  });
}

/// After a press he sees what was written down, and the same button does not wait there for a second one.
void _savedTests() {
  Json also(DeskApp app, Json payment) => {...packagePaymentJson(app.words), ...payment};

  testWidgets('a part is said to be saved with what is left, and the button is gone until he asks for more', (tester) async {
    final app = _desk(tester);
    await app.openAccount();
    app.server.api.adapter.instead(_payments).get([packagePaymentJson(app.words), also(app, {'id': 'pay-2', 'amount': 500})]);
    await tester.enterText(find.byKey(const ValueKey('received-amount')), '500');
    await app.receive();

    expect(find.text('اتسجّل 500 ج.م، الباقي 800 ج.م'), findsOneWidget);
    expect(find.byKey(const ValueKey('receive-money')), findsNothing);
    await app.tap(find.byKey(const ValueKey('more-money')));
    expect(find.byKey(const ValueKey('receive-money')), findsOneWidget);
    expect(app.sent('POST', _payments), hasLength(1));
    await app.close();
  });

  testWidgets('all the rest is said to be saved too', (tester) async {
    final app = _desk(tester);
    await app.openAccount();
    app.server.api.adapter.instead(_payments).get([packagePaymentJson(app.words), also(app, {'id': 'pay-2', 'amount': 1300})]);
    await app.receive();
    expect(find.text('اتسجّل 1,300 ج.م'), findsOneWidget);
    expect(find.text('مدفوعة بالكامل'), findsOneWidget);
    await app.close();
  });

  testWidgets('the answer was lost but the money is in the list: it is said to be saved', (tester) async {
    final app = _desk(tester, answer: 503);
    await app.openAccount();
    app.server.api.adapter.instead(_payments).getWith((_) => app.server.api.adapter.ok([
          packagePaymentJson(app.words),
          for (final sent in app.sent('POST', _payments)) also(app, {'id': sent!['paymentId'], 'amount': sent['amount']}),
        ]));
    await tester.enterText(find.byKey(const ValueKey('received-amount')), '500');
    await app.receive();
    expect(find.text('اتسجّل 500 ج.م، الباقي 800 ج.م'), findsOneWidget);
    expect(find.byKey(const ValueKey('receive-error')), findsNothing);
    await app.close();
  });

  testWidgets('the window waits while the money is on its way: back and a pull do nothing', (tester) async {
    final app = _desk(tester);
    await app.openAccount();
    final held = app.hold();
    await tester.tap(find.byKey(const ValueKey('receive-money')));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.flingFrom(tester.getRect(find.byType(BottomSheet)).topCenter + const Offset(0, 12), const Offset(0, 500), 2000);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey('receive-money')), findsOneWidget);
    held.release();
    await tester.pumpAndSettle();
    await app.close();
  });
}

void _correctTests() {
  Future<DeskApp> correcting(WidgetTester tester) async {
    final app = _desk(tester);
    await app.openAccount();
    await app.tap(find.byKey(const ValueKey('correct-pay-1')));
    return app;
  }

  testWidgets('a wrong amount is corrected with its reason', (tester) async {
    final app = await correcting(tester);
    await tester.enterText(find.byKey(const ValueKey('received-amount')).last, '50');
    await app.tap(find.byKey(const ValueKey('save-correction')));
    expect(find.text('اكتب السبب'), findsOneWidget, reason: 'the owner reads why later');
    expect(app.sent('POST', _correct), isEmpty);

    await tester.enterText(find.byKey(const ValueKey('correct-reason')), 'كتبنا 500 بدل 50');
    await app.tap(find.byKey(const ValueKey('save-correction')));
    final sent = app.sent('POST', _correct).single!;
    expect((sent['reason'], sent['amount'], sent['paymentMethod']), ('كتبنا 500 بدل 50', 50, 'Cash'));
    expect(sent['paymentId'], isNotNull);
    await app.close();
  });

  testWidgets('money that was never paid is taken off', (tester) async {
    final app = await correcting(tester);
    await app.tap(find.byKey(const ValueKey('never-paid')));
    await tester.enterText(find.byKey(const ValueKey('correct-reason')), 'لسه ما دفعتش');
    await app.tap(find.byKey(const ValueKey('save-correction')));
    expect(app.sent('POST', _correct).single, {'reason': 'لسه ما دفعتش'});
    await app.close();
  });

  testWidgets('a cancelled payment stays in the list with its reason and cannot be corrected again', (tester) async {
    final app = _desk(tester, payment: {'status': 'Voided', 'voidReason': 'مكررة'});
    await app.openAccount();
    expect(find.text('اتلغت: مكررة'), findsOneWidget);
    expect(find.byKey(const ValueKey('correct-pay-1')), findsNothing);
    expect(find.text('1,800 ج.م'), findsWidgets, reason: 'the whole price is owed again');
    await app.close();
  });
}
