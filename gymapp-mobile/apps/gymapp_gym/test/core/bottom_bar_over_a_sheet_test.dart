import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../helpers/desk_app.dart';
import '../helpers/gym_answers.dart';

/// A sheet covers the page but not the bar at the bottom: whatever is pressed there closes it first.
/// "More" used to open its menu over it, and the page chosen there opened with the sheet waiting
/// under it for the way back.
final _money = find.byKey(const ValueKey('package-money-pkg-1'));
final _sheet = find.byType(BottomSheet);
final _receive = find.byKey(const ValueKey('receive-money'));

Finder _tab(String name) => find.descendant(of: find.byType(NavigationBar), matching: find.text(name));

/// The payments of a member's package, partly paid, open over their page.
Future<DeskApp> _openPayments(WidgetTester tester) async {
  final app = DeskApp(tester);
  final payments = ApiEndpoints.packagePayments(const SessionPackageId('pkg-1'));
  app.server
    ..answersGet(ApiEndpoints.sessionPackages, [{...packageJson(app.words), 'paidAmount': 500, 'moneyState': 'PartPaid'}])
    ..answersGet(payments, [packagePaymentJson(app.words)])
    ..refusesPost(payments, 500, 'x');
  await app.open('/members/$kMemberId');
  await app.tap(_money);
  expect(_receive, findsOneWidget);
  return app;
}

void main() {
  useDeskPhone();

  for (final (tab, page) in const [
    ('الرئيسية', RoutePaths.dashboard),
    ('المدربين', RoutePaths.trainers),
    ('الأعضاء', RoutePaths.members),
  ]) {
    testWidgets('"$tab" closes it and opens its own page', (tester) async {
      final app = await _openPayments(tester);

      await app.tap(_tab(tab));

      expect((app.address, _sheet.evaluate().length), (page, 0));
      await app.close();
    });
  }

  testWidgets('"More" closes it and opens the menu alone', (tester) async {
    final app = await _openPayments(tester);

    await app.tap(_tab('المزيد'));
    expect(_receive, findsNothing);
    expect(_sheet, findsOneWidget);

    await app.back();
    expect((app.address, _sheet.evaluate().length), ('/members/$kMemberId', 0));
    await app.close();
  });

  testWidgets('money on its way is not left before its answer: a refusal is still read', (tester) async {
    final app = await _openPayments(tester);
    final answer = app.hold();
    await app.tap(_receive);

    for (final tab in ['الرئيسية', 'المزيد']) {
      await app.tap(_tab(tab));
      expect((app.address, _sheet.evaluate().length), ('/members/$kMemberId', 1), reason: tab);
    }

    answer.release();
    await tester.pumpAndSettle();
    expect(_receive, findsOneWidget);
    await app.tap(_tab('الرئيسية'));
    expect((app.address, _sheet.evaluate().length), (RoutePaths.dashboard, 0));
    await app.close();
  });
}
