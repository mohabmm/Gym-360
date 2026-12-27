import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/router.dart';

import '../helpers/member_screen.dart' show fillFields;
import 'member_app.dart';

void main() {
  MemberApp.setUpPhone();
  group('with nobody signed in', _signedOutTests);
  group('signing in', _signInTests);
  group('a forgotten password', _forgottenPasswordTests);
  group('signing out', _signOutTests);
}

Future<void> _signIn(WidgetTester tester, MemberApp app, {String email = 'member@test.local', String password = 'secret-1'}) async {
  await fillFields(tester, {'البريد الإلكتروني': email, 'كلمة المرور': password});
  await app.tap(tester, find.widgetWithText(AppButton, 'تسجيل الدخول'));
}

void _signedOutTests() {
  memberTest('every address of the app is the sign-in screen, and nothing is asked of the server', (tester, app) async {
    await app.open(tester, signedIn: false);

    // Members are added at the desk: the sign-up screens are closed too.
    for (final address in [AppRoutes.home, AppRoutes.membership, AppRoutes.settings, AppRoutes.register, AppRoutes.consent]) {
      await app.go(tester, address);
      expect(app.at, AppRoutes.login, reason: address);
    }
    expect(app.server.http.recorded, isEmpty);
    expect(find.text('الجيم هو اللي بيعمل حسابك. اسأل موظف الاستقبال.'), findsOneWidget);
  });

  memberTest('the member who signs in never sees the sign-in screen again, even from its address', (tester, app) async {
    await app.open(tester);

    await app.go(tester, AppRoutes.login);

    expect(app.at, AppRoutes.home);
  });
}

void _signInTests() {
  memberTest('opens the member\'s home with their gym\'s features and packages', (tester, app) async {
    app.server.answers[ApiEndpoints.featureFlagsMe] = ptGymFlags();
    await app.open(tester, signedIn: false);

    await _signIn(tester, app, email: '  member@test.local ');

    final sent = app.server.sent('POST', ApiEndpoints.login).single as Map;
    expect((sent['email'], sent['password']), ('member@test.local', 'secret-1'));
    expect(app.at, AppRoutes.home);
    expect(find.text('باقي 7 من 10 حصص'), findsOneWidget);
    expect(app.server.reads(ApiEndpoints.featureFlagsMe), 1);
    expect(find.text('التمارين'), findsNothing, reason: 'this gym has no workouts tab');
  });

  for (final (what, email, password, says) in const [
    ('nothing typed', '', '', ['البريد الإلكتروني مطلوب', 'كلمة المرور مطلوبة']),
    ('an address that is not one', 'mona', 'x', ['بريد إلكتروني غير صالح']),
  ]) {
    memberTest('$what is pointed out on the form, and nothing is sent', (tester, app) async {
      await app.open(tester, signedIn: false);

      await _signIn(tester, app, email: email, password: password);

      for (final line in says) {
        expect(find.text(line), findsOneWidget);
      }
      expect(app.server.sent('POST', ApiEndpoints.login), isEmpty);
    });
  }

  // The server's own words are English.
  for (final (why, status, code, says) in const [
    ('a wrong password', 401, 'User.InvalidCredentials', 'البريد الإلكتروني أو كلمة المرور غير صحيحة.'),
    ('an account the gym stopped', 403, 'User.AccountSuspended', 'حسابك موقوف. كلّم الاستقبال في الجيم.'),
    ('a deleted account', 403, 'User.AccountDeleted', 'الحساب ده اتمسح. كلّم الاستقبال في الجيم.'),
    ('a server in trouble', 500, 'ERROR', 'حصلت مشكلة. جرّب تاني بعد شوية.'),
  ]) {
    memberTest('refused for $why says so in Arabic, and the form is still there to try again', (tester, app) async {
      app.server.refuse(ApiEndpoints.login, status, code);
      await app.open(tester, signedIn: false);

      await _signIn(tester, app);
      expect(find.text(says), findsOneWidget);

      app.server.recover(ApiEndpoints.login);
      await app.tap(tester, find.widgetWithText(AppButton, 'تسجيل الدخول'));
      expect(app.at, AppRoutes.home);
    });
  }
}

void _forgottenPasswordTests() {
  Future<void> ask(WidgetTester tester, MemberApp app) async {
    await app.open(tester, signedIn: false);
    await fillFields(tester, {'البريد الإلكتروني': 'member@test.local'});
    await app.tap(tester, find.text('نسيت كلمة المرور؟'));
    await app.tap(tester, find.text('إرسال'));
  }

  Future<void> choose(WidgetTester tester, MemberApp app, {String code = '123456', String password = 'new-secret'}) async {
    await tester.enterText(find.byKey(const Key('reset_code')), code);
    await fillFields(tester, {'كلمة المرور الجديدة': password});
    await app.tap(tester, find.text('غيّر كلمة المرور'));
  }

  // The server mails a code. The app used to say "a link was sent" and had nowhere to type the code.
  memberTest('a code is mailed, and with it the member picks a new one', (tester, app) async {
    await ask(tester, app);
    expect(app.server.sent('POST', ApiEndpoints.forgotPassword), [
      {'email': 'member@test.local'},
    ]);

    await choose(tester, app);

    expect(app.server.sent('POST', ApiEndpoints.resetPassword), [
      {'email': 'member@test.local', 'code': '123456', 'newPassword': 'new-secret'},
    ]);
    expect(find.text('كلمة المرور اتغيّرت. سجّل دخولك بيها.'), findsOneWidget);
    expect(find.byKey(const Key('reset_code')), findsNothing);
  });

  memberTest('a wrong code says so and can be typed again', (tester, app) async {
    app.server.refuse(ApiEndpoints.resetPassword, 400, 'User.InvalidOtp');
    await ask(tester, app);

    await choose(tester, app);
    expect(find.text('الكود مش صح. راجع آخر رسالة وصلتك.'), findsOneWidget);

    app.server.recover(ApiEndpoints.resetPassword);
    await app.tap(tester, find.text('غيّر كلمة المرور'));
    expect(find.text('كلمة المرور اتغيّرت. سجّل دخولك بيها.'), findsOneWidget);
  });

  memberTest('a code cut short or a password under 8 letters is not sent', (tester, app) async {
    await ask(tester, app);

    await choose(tester, app, code: '123', password: 'short');

    expect(find.text('الكود 6 أرقام'), findsOneWidget);
    expect(find.text('8 حروف أو أرقام على الأقل'), findsOneWidget);
    expect(app.server.sent('POST', ApiEndpoints.resetPassword), isEmpty);
  });

  memberTest('when the code could not be asked for, the member is told and is not asked for one', (tester, app) async {
    app.server.refuse(ApiEndpoints.forgotPassword, 500);

    await ask(tester, app);

    expect(find.text('تعذر إرسال الطلب، حاول مرة أخرى.'), findsOneWidget);
    expect(find.byKey(const Key('reset_code')), findsNothing);
  });

  memberTest('backing out sends nothing', (tester, app) async {
    await app.open(tester, signedIn: false);
    await app.tap(tester, find.text('نسيت كلمة المرور؟'));
    await app.tap(tester, find.text('إلغاء'));

    expect(app.server.sent('POST', ApiEndpoints.forgotPassword), isEmpty);
  });
}

void _signOutTests() {
  memberTest('goes back to the sign-in screen, and the next member sees only their own', (tester, app) async {
    await app.open(tester);
    expect(find.text('Mona'), findsOneWidget);
    await app.go(tester, AppRoutes.settings);

    await app.tap(tester, find.text('تسجيل الخروج'));
    await app.tap(tester, find.text('خروج'));
    expect(app.at, AppRoutes.login);
    expect(find.byKey(const Key('signed_out_notice')), findsNothing, reason: 'the member did this themselves');

    final sara = {...member(), 'id': 'user-2', 'firstName': 'Sara'};
    app.server.replies['POST ${ApiEndpoints.login}'] = {...app.server.replies['POST ${ApiEndpoints.login}'] as Map, 'user': sara};
    app.server.answers[ApiEndpoints.profile] = sara;
    app.server.refuse(ApiEndpoints.myPackages, 500);
    await _signIn(tester, app);

    expect(find.text('Sara'), findsOneWidget);
    expect(find.text('باقي 7 من 10 حصص'), findsNothing, reason: 'that was the first member');
  });

  memberTest('by the server says why the member is back on the sign-in screen', (tester, app) async {
    await app.open(tester);
    for (final path in [ApiEndpoints.myPackages, ApiEndpoints.refreshToken]) {
      app.server.refuse(path, 401, 'UNAUTHORIZED');
    }

    await app.leaveAndComeBack(tester);

    expect(app.at, AppRoutes.login);
    expect(find.text('تم تسجيل خروجك. سجّل دخولك تاني.'), findsOneWidget);
  });
}
