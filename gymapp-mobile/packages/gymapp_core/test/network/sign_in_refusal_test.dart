import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

void main() {
  ApiException told(String message, {String code = SignInRefusal.tooManyTriesCode, int status = 429}) =>
      ApiException(message: message, statusCode: status, errorCode: code);

  test('too many wrong passwords says how long to wait, in the words Arabic uses for the number', () {
    String ar(int n) => SignInRefusal.of(told('Too many wrong tries. Wait $n minutes and try again.'), isArabic: true)!;

    expect(ar(1), 'كلمة المرور اتكتبت غلط كذا مرة. استنى دقيقة وجرّب تاني.');
    expect(ar(2), contains('استنى دقيقتين'));
    expect(ar(5), contains('استنى 5 دقايق'));
    expect(ar(15), contains('استنى 15 دقيقة'));
    expect(SignInRefusal.of(told('Wait 5 minutes'), isArabic: false), 'Wrong password too many times. Wait 5 minutes and try again.');
  });

  test('somebody who left the gym is told so, and any other error is left to the screen', () {
    expect(SignInRefusal.of(told('x', code: SignInRefusal.leftGymCode, status: 403), isArabic: true), contains('مابقاش ضمن الجيم'));
    expect(SignInRefusal.of(told('x', code: 'User.InvalidCredentials', status: 401), isArabic: true), isNull);
    expect(SignInRefusal.of(StateError('x'), isArabic: true), isNull);
  });
}
