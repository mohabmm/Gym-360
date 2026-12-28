import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import '../helpers/member_screen.dart' show fillFields;
import '../integration/helpers/sample_payloads.dart';
import 'member_app.dart';

final _screen = find.text('اختار كلمة مرور جديدة');

/// Mona signs in with the password reception gave her; [canSkip] is the super admin's switch.
extension on MemberApp {
  void onFirstPassword({bool canSkip = true, bool yes = true}) {
    final mona = {...member(), 'onFirstPassword': yes, 'canSkipNewPassword': yes && canSkip};
    server.answers[ApiEndpoints.profile] = mona;
    server.replies['POST ${ApiEndpoints.login}'] = {...Samples.authResponse(), 'user': mona};
  }

  Future<void> signIn(WidgetTester tester) async {
    await fillFields(tester, {'البريد الإلكتروني': 'member@test.local', 'كلمة المرور': 'reception-1'});
    await tap(tester, find.widgetWithText(AppButton, 'تسجيل الدخول'));
  }

  Future<void> choose(WidgetTester tester, String password) async {
    await fillFields(tester, {'كلمة المرور الجديدة': password, 'اكتبها تاني': password});
    await tap(tester, find.text('حفظ'));
  }
}

void main() {
  MemberApp.setUpPhone();

  memberTest('the member chooses their own right after signing in, lands on home, and stays signed in', (tester, app) async {
    app.onFirstPassword();
    await app.open(tester, signedIn: false);
    await app.signIn(tester);
    expect(_screen, findsOneWidget);

    app.onFirstPassword(yes: false);
    await app.choose(tester, 'mine-now-9');

    final sent = app.server.sent('POST', ApiEndpoints.changePassword).single as Map;
    expect((sent['currentPassword'], sent['newPassword'], sent['refreshToken']), ('reception-1', 'mine-now-9', await app.storage.getRefreshToken()));
    expect(app.at, AppRoutes.home);
    expect(find.text('باقي 7 من 10 حصص'), findsOneWidget);
    await app.restart(tester);
    expect(_screen, findsNothing);
  });

  memberTest('skipped, it does not come back on this phone, also after signing out and in', (tester, app) async {
    app.onFirstPassword();
    await app.open(tester, signedIn: false);
    await app.signIn(tester);
    await app.tap(tester, find.text('تخطي'));
    expect(app.at, AppRoutes.home);

    await app.restart(tester);
    expect(_screen, findsNothing);
    await app.go(tester, AppRoutes.settings);
    await app.tap(tester, find.text('تسجيل الخروج').last);
    await app.tap(tester, find.text('خروج'));
    await app.signIn(tester);
    expect(_screen, findsNothing);
    expect(app.at, AppRoutes.home);
  });

  memberTest('once skipping is off, a link or a notice leads to it first, and to its page after', (tester, app) async {
    app.onFirstPassword();
    await app.open(tester);
    await app.tap(tester, find.text('تخطي'));

    app.onFirstPassword(canSkip: false);
    await app.restart(tester);
    app.pushes.tap(AppRoutes.membership);
    await MemberApp.settle(tester);
    expect(_screen, findsOneWidget);
    expect(find.text('تخطي'), findsNothing);

    app.onFirstPassword(yes: false);
    await fillFields(tester, {'كلمة المرور الحالية': 'reception-1'});
    await app.choose(tester, 'mine-now-9');
    expect(_screen, findsNothing);
    expect(app.at, AppRoutes.membership);
  });

  memberTest('with the server down it still stands in the way, and signing out leads to the sign-in', (tester, app) async {
    app.onFirstPassword(canSkip: false);
    await app.open(tester);
    await app.restart(tester);
    app.server.refuse(ApiEndpoints.profile, 503);
    await app.restart(tester);
    expect(_screen, findsOneWidget, reason: 'the phone remembers');

    await app.tap(tester, find.text('تسجيل الخروج'));

    expect(_screen, findsNothing);
    expect(app.at, AppRoutes.login);
  });

  // The server before this change says nothing about it.
  memberTest('an answer without a word about passwords opens the app as before', (tester, app) async {
    await app.open(tester);
    expect(app.at, AppRoutes.home);
  });
}
