import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_gym/core/router.dart';

import '../helpers/desk_app.dart';
import '../helpers/gym_answers.dart';
import '../integration/helpers/test_api_client.dart';

final _screen = find.text('اختار كلمة مرور جديدة');

/// Heba, the new receptionist, on the password the owner gave her.
Json _heba({required bool canSkip, bool onFirstPassword = true}) => {
      'id': 'u-1',
      'email': 'heba@gym.eg',
      'firstName': 'هبة',
      'lastName': 'سمير',
      'role': 'staff',
      'gymId': kGymId,
      'onFirstPassword': onFirstPassword,
      'canSkipNewPassword': canSkip,
    };

extension on DeskApp {
  Future<void> signIn(WidgetTester tester, {bool canSkip = true}) async {
    final api = server.api.adapter;
    api.onPost(ApiEndpoints.login, respond: (_) => api.ok({
          'accessToken': 'fresh', 'refreshToken': 'fresh-refresh', 'expiresAt': '2027-12-28T00:00:00Z', 'user': _heba(canSkip: canSkip),
        }));
    server.accepts(ApiEndpoints.changePassword);
    signedIn = false;
    await open();
    await tester.enterText(find.byType(TextFormField).at(0), 'heba@gym.eg');
    await tester.enterText(find.byType(TextFormField).at(1), 'owner-gave-1');
    await tap(find.text('تسجيل الدخول'));
  }
}

void main() {
  useDeskPhone();

  testWidgets('a new receptionist chooses her own password, then the desk opens', (tester) async {
    final app = DeskApp(tester);
    await app.signIn(tester, canSkip: false);
    expect(_screen, findsOneWidget);
    await app.back();
    expect(_screen, findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'mine-now-9');
    await tester.enterText(find.byType(TextFormField).last, 'mine-now-9');
    await app.tap(find.text('حفظ'));

    final sent = app.sent('POST', ApiEndpoints.changePassword).single;
    expect((sent?['currentPassword'], sent?['newPassword'], sent?['refreshToken']), ('owner-gave-1', 'mine-now-9', 'fresh-refresh'));
    expect(app.address, RoutePaths.dashboard);
    expect(_screen, findsNothing);
    await app.close();
  });

  testWidgets('skipping opens the desk', (tester) async {
    final app = DeskApp(tester);
    await app.signIn(tester);

    await app.tap(find.text('تخطي'));

    expect(_screen, findsNothing);
    expect(app.address, RoutePaths.dashboard);
    await app.close();
  });

  for (final role in ['receptionist', 'owner']) {
    testWidgets('$role: the password can be changed later from the settings', (tester) async {
      final app = DeskApp(tester, role: role);
      app.server.accepts(ApiEndpoints.changePassword);
      await app.open(RoutePaths.gymProfile);

      await app.tapText('تغيير كلمة المرور');
      await tester.enterText(find.byType(TextFormField).first, 'owner-gave-1');
      await tester.enterText(find.byType(TextFormField).last, 'mine-now-9');
      await app.tapText('حفظ');

      expect(app.sent('POST', ApiEndpoints.changePassword).single?['newPassword'], 'mine-now-9');
      expect(find.textContaining('كلمة المرور اتغيّرت'), findsOneWidget);
      expect(app.address, RoutePaths.gymProfile);
      await app.close();
    });
  }

  for (final (role, said) in [('receptionist', 'من المدير أو المالك'), ('manager', 'من المالك'), ('owner', 'من فريق جيم 360')]) {
    testWidgets('$role: who forgot the current one is told who can give another', (tester) async {
      final app = DeskApp(tester, role: role);
      app.server.refusesPost(ApiEndpoints.changePassword, 401, ApiException.wrongPasswordCode);
      await app.open(RoutePaths.gymProfile);

      await app.tapText('تغيير كلمة المرور');
      await tester.enterText(find.byType(TextFormField).first, 'forgotten-1');
      await tester.enterText(find.byType(TextFormField).last, 'mine-now-9');
      await app.tapText('حفظ');

      expect(find.textContaining('اطلب واحدة جديدة $said.'), findsOneWidget);
      await app.close();
    });
  }
}
