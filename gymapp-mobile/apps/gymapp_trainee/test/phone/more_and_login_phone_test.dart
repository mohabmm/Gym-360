import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/providers.dart';
import 'package:gymapp_trainee/features/auth/presentation/providers/auth_providers.dart';
import 'package:gymapp_trainee/features/auth/presentation/screens/login_screen.dart';
import 'package:gymapp_trainee/features/more/presentation/more_screen.dart';

import 'phone_harness.dart';

const _longError = 'مش قادرين نوصل للسيرفر. اتأكد من النت وجرّب تاني. مش قادرين نوصل للسيرفر. اتأكد من النت وجرّب تاني.';

void main() {
  onEveryPhone('More fits with a long member name', (tester, phone) async {
    final scene = PhoneScene(const MoreScreen(), overrides: [authProvider.overrideWith(SignedInMember.new)]);
    await scene.show(tester, phone);

    expect(find.byKey(const Key('more_user_card')), findsOneWidget);
    expect(find.text('باقاتي'), findsOneWidget);
    await scrollThrough(tester);
    expectFits(tester);
  });

  testWidgets('More lists only what a PT gym has on, in dark mode too', (tester) async {
    final scene = PhoneScene(
      const MoreScreen(),
      overrides: [authProvider.overrideWith(SignedInMember.new)],
      brightness: Brightness.dark,
    );
    await scene.show(tester, Phone.smallAndroid);

    expect(find.text('خطتي'), findsOneWidget);
    expect(find.text('تمريني'), findsOneWidget);
    expect(find.text('الإعدادات'), findsOneWidget);
    expect(find.text('التغذية'), findsNothing);
  });

  testWidgets('the member number reads left to right on an Arabic screen', (tester) async {
    await const PhoneScene(Scaffold(body: MoreUserCard(user: longNamedMember))).show(tester, Phone.iphone);

    expect(tester.widget<Text>(find.text('#100245')).textDirection, TextDirection.ltr);
  });

  onEveryPhone('Login fits with a long error and large text', (tester, phone) async {
    final scene = PhoneScene(
      const LoginScreen(),
      overrides: [loginFormProvider.overrideWith((ref) => const LoginFormState(error: _longError))],
    );
    await scene.show(tester, phone);

    expect(find.byKey(const Key('login_error')), findsOneWidget);
    await scrollThrough(tester);
    expectFits(tester);
  });

  testWidgets('the email field on the login screen types left to right in Arabic', (tester) async {
    await const PhoneScene(LoginScreen()).show(tester, Phone.iphone);

    final email = tester.widget<TextField>(find.byType(TextField).first);
    expect(email.textDirection, TextDirection.ltr);
    expect(email.textAlign, TextAlign.end);
  });

  test('a dropped connection at sign-in reads in Arabic, not as a raw error', () {
    const offline = ApiException(message: 'Connection error', statusCode: 0, errorCode: ConnectionErrorText.networkCode);

    expect(localizeLoginError(offline, true), ConnectionErrorText.offline(isArabic: true));
  });
}
