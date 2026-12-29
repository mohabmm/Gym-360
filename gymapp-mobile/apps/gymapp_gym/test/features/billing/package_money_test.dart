import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';
import 'package:gymapp_gym/features/billing/presentation/package_money.dart';
import 'package:gymapp_gym/features/members/presentation/widgets/assign_trainer_form.dart';

import '../../helpers/desk_app.dart';
import '../../helpers/gym_answers.dart';

const _packages = ApiEndpoints.sessionPackages;

SessionPackageModel _package(String? state, {double paid = 0, double price = 3000}) => SessionPackageModel(
    id: 'p', name: '12 sessions', totalSessions: 12, remainingSessions: 5, totalPrice: MoneyModel(amount: price), paidAmount: paid, moneyState: state);

void main() {
  useDeskPhone();
  _wordsTests();
  _listTests();
  _profileTests();
}

void _wordsTests() {
  test('a package says what was paid of its price, in the words of the desk', () {
    String? ar(SessionPackageModel p) => p.moneyText(isArabic: true);
    expect(ar(_package('PartPaid', paid: 1000)), 'مدفوع 1,000 من 3,000 ج.م');
    expect(ar(_package('Paid', paid: 3000)), 'مدفوعة بالكامل');
    expect(ar(_package('NotPaid')), 'لسه ما اتدفعش (3,000 ج.م)', reason: 'the desk is about to ask for it');
    expect(_package('PartPaid', paid: 1000).moneyText(isArabic: false), 'Paid 1,000 of EGP 3,000');
    expect(_package('NotPaid').moneyText(isArabic: false), 'Not paid yet (EGP 3,000)');
  });

  // Sold before the app asked about money: it may well be paid, so it is not called a debt.
  test('a package nobody wrote anything about is not called a debt', () {
    expect(_package('NotRecorded').moneyText(isArabic: true), 'مفيش دفعة مسجلة');
    expect([for (final s in ['PartPaid', 'NotPaid', 'NotRecorded', 'Paid', 'Free', null]) _package(s).isOwed],
        [true, true, false, false, false, false]);
    expect(_package(null).moneyText(isArabic: true), isNull, reason: 'an older server does not say');
  });

  test('only more money than is left to pay is asked about', () {
    final part = _package('PartPaid', paid: 1000);
    expect(part.overpaidQuestion(2000, isArabic: true), isNull);
    expect(part.overpaidQuestion(2500, isArabic: true), contains('2,000'));
    expect(_package('Paid', paid: 3000).overpaidQuestion(100, isArabic: true), contains('مدفوعة بالكامل'));
    expect(_package(null).overpaidQuestion(9000, isArabic: true), isNull);
  });

  test('"not paid yet" on the coach form is said to the server, and records no money', () {
    final draft = AssignTrainerDraft()
      ..trainerId = 'c1'
      ..paymentMethod = null;
    draft.sessions.text = '8';
    draft.price.text = '1200';
    const target = (gymId: 'g', memberId: 'm', assignedBy: 'd');
    expect(quickAssignPayload(target, draft), containsPair('notPaidYet', true));
    expect(quickAssignPayload(target, draft).containsKey('paymentMethod'), isFalse);
    draft.price.text = '';
    expect(quickAssignPayload(target, draft).containsKey('notPaidYet'), isFalse, reason: 'free sessions owe nothing');
    draft.dispose();
  });
}

void _listTests() {
  testWidgets('the packages list shows who paid, and can show only who still owes', (tester) async {
    final app = DeskApp(tester);
    app.server.answersGet(_packages, [{...packageJson(app.words), 'paidAmount': 1000, 'moneyState': 'PartPaid'}]);
    await app.open(RoutePaths.activePackages);
    expect(find.text('مدفوع 1,000 من 1,800 ج.م'), findsOneWidget);

    app.server.api.adapter.instead(_packages).get([
      {...packageJson(app.words), 'id': 'pkg-used', 'remainingSessions': 0, 'status': 'Exhausted', 'paidAmount': 0, 'moneyState': 'NotPaid'},
    ]);
    await app.tapText('عليهم فلوس');

    expect(app.server.api.adapter.recorded.last.query['owes'], ['true']);
    expect(find.text('لسه ما اتدفعش (1,800 ج.م)'), findsOneWidget);
    await app.close();
  });

  // It said "Active packages" above the cancelled ones and above packages that were used up.
  testWidgets('the title says which packages are on the page', (tester) async {
    final app = DeskApp(tester);
    await app.open(RoutePaths.activePackages);
    Finder title(String text) => find.descendant(of: find.byType(AppBar), matching: find.text(text));
    expect(title('الباقات النشطة'), findsOneWidget);
    await app.tapText('عليهم فلوس');
    expect(title('باقات عليها فلوس'), findsOneWidget);
    await app.tapText('اتلغى الباقي');
    expect(title('باقات اتلغى باقيها'), findsOneWidget);
    await app.close();
  });

  testWidgets('nobody owes: the list says so instead of "no packages"', (tester) async {
    final app = DeskApp(tester);
    await app.open(RoutePaths.activePackages);
    app.server.api.adapter.instead(_packages).get(const []);
    await app.tapText('عليهم فلوس');
    expect(find.text('مفيش حد عليه فلوس باقات'), findsOneWidget);
    await app.close();
  });
}

void _profileTests() {
  testWidgets("a member's page shows each package that is not all paid, also a finished one", (tester) async {
    final app = DeskApp(tester);
    app.server.answersGet(_packages, [
      {...packageJson(app.words), 'paidAmount': 1800, 'moneyState': 'Paid'},
      {...packageJson(app.words), 'id': 'pkg-0', 'remainingSessions': 0, 'status': 'Exhausted', 'paidAmount': 500, 'moneyState': 'PartPaid'},
    ]);
    await app.open('/members/$kMemberId');
    expect(find.text('مدفوع 500 من 1,800 ج.م'), findsOneWidget);
    expect(find.text('مدفوعة بالكامل'), findsOneWidget);
    expect(find.textContaining('باقي 3 حصص من 12'), findsWidgets);
    expect(find.text('خلصت'), findsOneWidget, reason: 'each package says its own state beside its money');
    await app.close();
  });

  // "Paid 1,000 of 2,4…": the desk could not read how much is left.
  testWidgets('the amount still owed is never cut off, also with large letters on a small phone', (tester) async {
    tester.view.physicalSize = const Size(360, 640) * tester.view.devicePixelRatio;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = DeskApp(tester);
    app.server.answersGet(_packages, [{...packageJson(app.words), 'paidAmount': 500, 'moneyState': 'PartPaid'}]);
    await app.open('/members/$kMemberId');
    final owed = find.text('مدفوع 500 من 1,800 ج.م', skipOffstage: false);
    await tester.ensureVisible(owed);
    expect(tester.renderObject<RenderParagraph>(find.descendant(of: owed, matching: find.byType(RichText))).didExceedMaxLines, isFalse);
    await app.close();
  });

  // The app locked her to a coach who had left, and the server refused every sale with him.
  testWidgets('a member whose coach left the gym can be given another one, and is told what happens to the sessions', (tester) async {
    final app = DeskApp(tester);
    app.server.answersGet(_packages, [{...packageJson(app.words), 'trainerName': 'هاني', 'coachLeft': true}]);
    await app.open('/members/$kMemberId');
    expect(find.textContaining('هتتنقل للمدرب الجديد'), findsOneWidget);

    await app.tap(find.byKey(const ValueKey('member-assign-package')));
    expect(find.byKey(const ValueKey('locked-coach')), findsNothing);
    expect(find.text('اختر المدرب'), findsOneWidget);
    await app.close();
  });
}
