import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import 'member_app.dart';

/// The page was in the app and nothing opened it.
void main() {
  MemberApp.setUpPhone();

  for (final (where, from) in [('home', AppRoutes.home), ('the packages page', AppRoutes.membership)]) {
    memberTest('the coach\'s name on $where opens the coach\'s page', (tester, app) async {
      await app.open(tester);
      await app.go(tester, from);

      await app.tap(tester, find.text('مع كابتن Omar').first);

      expect(app.at, '/more/trainer/trainer-1');
      expect(find.text('كابتن Omar Hassan'), findsOneWidget);
    });
  }

  memberTest('a session leads to the coach who gave it', (tester, app) async {
    app.server.answers[ApiEndpoints.sessionById(const SessionId('x4'))] = sessionDetailJson('x4');
    await app.open(tester);
    await app.go(tester, '/schedule/sessions/x4');

    await app.tap(tester, find.text('Omar'));

    expect(app.at, '/more/trainer/trainer-1');
  });
}
