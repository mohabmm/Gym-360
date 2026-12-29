import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/auth/presentation/screens/login_screen.dart';

void main() {
  group('localizeLoginError', () {
    const wrongCredentials = UnauthorizedException(
      message: 'The provided credentials are invalid.',
    );

    test('wrong password reads in Arabic on an Arabic UI', () {
      expect(
        localizeLoginError(wrongCredentials, true),
        'البريد الإلكتروني أو كلمة المرور غير صحيحة.',
      );
    });

    test('wrong password reads in English on an English UI', () {
      expect(
        localizeLoginError(wrongCredentials, false),
        'Incorrect email or password.',
      );
    });

    test('a coach or desk account on this app reads which app to use, in the language of the screen', () {
      const wrongApp = ApiException(
        message: 'This app is for members only. Use the role-specific app for your account.',
        statusCode: 403,
        errorCode: 'WRONG_APP_FOR_ROLE',
      );
      expect(localizeLoginError(wrongApp, true), 'الأبلكيشن ده للأعضاء بس. ادخل من الأبلكيشن الخاص بحسابك.');
      expect(localizeLoginError(wrongApp, false), wrongApp.message);
    });

    test('any other refusal is worded for the member, never in the server\'s own English', () {
      const locked = ApiException(
        message: 'Account locked',
        statusCode: 423,
        errorCode: 'ACCOUNT_LOCKED',
      );
      expect(localizeLoginError(locked, true), 'حصلت مشكلة. جرّب تاني بعد شوية.');
    });
  });

  test('too many wrong passwords says to wait, not that the password is wrong (X-21)', () {
    const error = ApiException(message: 'Too many wrong tries. Wait 1 minute and try again.', statusCode: 429, errorCode: 'User.TooManyTries');
    expect(localizeLoginError(error, true), 'كلمة المرور اتكتبت غلط كذا مرة. استنى دقيقة وجرّب تاني.');
  });
}
