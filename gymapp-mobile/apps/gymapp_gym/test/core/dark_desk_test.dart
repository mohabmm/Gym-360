import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/providers.dart';

import '../../../../packages/gymapp_core/test/support/readable.dart';
import '../helpers/desk_app.dart';
import '../helpers/gym_answers.dart';

/// The desk works in the evening with the dark look on: the sessions left were dim green on navy and
/// the button that cancels a sale was white words on pale pink.
void main() {
  useDeskPhone();

  Future<DeskApp> dark(WidgetTester tester) async {
    final app = DeskApp(tester)..server.answersGet(ApiEndpoints.sessionPackages, [
      {
        ...packageJson(GymWords.arabic),
        'totalSessions': 10, 'remainingSessions': 10, 'totalPrice': 2000, 'paidAmount': 500, 'amountDue': 2000, 'takenValue': 0,
        'moneyState': 'PartPaid',
      },
    ]);
    await app.open('/members/$kMemberId');
    app.state.read(themeModeProvider.notifier).state = ThemeMode.dark;
    await tester.pumpAndSettle();
    return app;
  }

  testWidgets("a member's page can be read", (tester) async {
    final app = await dark(tester);
    expect(hardToRead(tester, least: 4.5), isEmpty);
    await app.close();
  });

  testWidgets('so can the window that cancels a wrong sale', (tester) async {
    final app = await dark(tester);
    await app.tap(find.byKey(const ValueKey('wrong-sale-pkg-1')));
    await app.tap(find.byKey(const ValueKey('wrong-package')));
    expect(hardToRead(tester, least: 3.5), isEmpty);
    await app.close();
  });
}
