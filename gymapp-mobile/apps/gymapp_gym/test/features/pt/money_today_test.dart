import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/features/pt/presentation/screens/pt_dashboard_screen.dart';

import '../../helpers/desk_server.dart';

/// X-3: at the end of the day the desk counts the till. «النهارده» said how many packages were sold and
/// never how much money came in.
void main() {
  Future<void> open(WidgetTester tester, Map<String, Object?> money) async {
    final server = DeskServer()
      ..answersGet(ApiEndpoints.ptDashboard, {
        'totals': {'renewals': 1, 'newPaidPackages': 2, 'sessionsLogged': 5, ...money},
        'coaches': <Object>[],
      });
    await server.open(tester, const PtDashboardScreen(), role: 'manager');
    await tester.tap(find.text('النهارده'));
    await tester.pumpAndSettle();
  }

  final tile = find.byKey(const ValueKey('period-money'));

  testWidgets('says what came in, what went back to members and what is kept', (tester) async {
    await open(tester, {'moneyReceived': 3400.0, 'moneyGivenBack': 500.0});
    expect(find.descendant(of: tile, matching: find.text('3,400 ج.م')), findsOneWidget);
    expect(find.text('رجع للأعضاء 500 ج.م، الصافي 2,900 ج.م'), findsOneWidget);
  });

  testWidgets('nothing given back: only what came in, also when it is nothing', (tester) async {
    await open(tester, {'moneyReceived': 0, 'moneyGivenBack': 0});
    expect(find.descendant(of: tile, matching: find.text('0 ج.م')), findsOneWidget);
    expect(find.textContaining('رجع للأعضاء'), findsNothing);
  });

  testWidgets('an older server does not count it: nothing is said, and not a zero', (tester) async {
    await open(tester, const {});
    expect(find.text('5'), findsOneWidget);
    expect(tile, findsNothing);
  });
}
