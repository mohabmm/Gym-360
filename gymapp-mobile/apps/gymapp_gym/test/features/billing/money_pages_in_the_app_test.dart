import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../../helpers/desk_app.dart';
import '../../helpers/gym_answers.dart';

/// Every text on the card with [key].
List<String?> _texts(WidgetTester tester, Key key) =>
    [for (final text in tester.widgetList<Text>(find.descendant(of: find.byKey(key), matching: find.byType(Text)))) text.data];

void main() {
  useDeskPhone();
  _revenueTests();
  _packagesTests();
}

void _revenueTests() {
  // "Try again" read the payments again but not the total, which stayed a dash.
  testWidgets('with the network back, "try again" brings the total too', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    app.server
      ..refusesGet(ApiEndpoints.payments, 503, 'DOWN')
      ..refusesGet(ApiEndpoints.revenue, 503, 'DOWN');
    await app.open(RoutePaths.revenueDashboard);
    expect(find.text('خطأ في تحميل البيانات'), findsOneWidget);

    app.server.api.adapter
      ..instead(ApiEndpoints.payments).get({
        'items': [paymentJson(app.words), {...paymentJson(app.words), 'id': 'pay-2', 'status': 'Pending', 'amount': 90, 'memberName': '', 'purpose': 'Product'}],
        'totalCount': 2,
      })
      ..instead(ApiEndpoints.revenue).get({'totalRevenue': 1890});
    await app.retry();

    expect(find.text('1,890 ج.م'), findsOneWidget);
    expect(find.text('منى علي'), findsOneWidget);
    expect(find.text('90 ج.م'), findsOneWidget, reason: 'a payment with no name is known by its amount');
    expect(find.text('90 ج.م · منتج · 20/12/2026'), findsOneWidget);
    expect(find.text('معلق'), findsOneWidget);
    await app.close();
  });

  testWidgets('pulling the page down reads the payments and the total again', (tester) async {
    final app = DeskApp(tester, role: 'owner');
    await app.open(RoutePaths.revenueDashboard);
    app.server.api.adapter.instead(ApiEndpoints.revenue).get({'totalRevenue': 200000});
    await tester.fling(find.byType(ListView).last, const Offset(0, 900), 2000);
    await tester.pumpAndSettle();

    expect(find.text('200,000 ج.م'), findsOneWidget);
    await app.close();
  });
}

void _packagesTests() {
  testWidgets('running packages name the member even when the list sends only an id, and an unnamed package has no empty line', (tester) async {
    final app = DeskApp(tester);
    app.server.answersGet(ApiEndpoints.sessionPackages, [
      {...packageJson(app.words), 'remainingSessions': 9},
      {...packageJson(app.words), 'id': 'pkg-2', 'remainingSessions': 2, 'memberName': null, 'name': ' '},
    ]);
    await app.open(RoutePaths.activePackages);

    expect(_texts(tester, const ValueKey('active-package-pkg-1')), ['منى علي', 'باقة الصيف', 'باقي 9 حصص من 12']);
    expect(_texts(tester, const ValueKey('active-package-pkg-2')), ['منى علي', 'باقي حصتين من 12']);
    // The bar says the same as the words beside it: 9 of 12 left is a bar three quarters full.
    final left = tester.widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).map((bar) => bar.value);
    expect(left, [closeTo(2 / 12, 0.001), closeTo(9 / 12, 0.001)]);
    await app.close();
  });
}
