import '../utils/arabic_counts.dart';
import 'api_exceptions.dart';

/// Why the server does not let somebody in though nothing is wrong with what they typed, in all
/// three apps: too many wrong passwords for this account, or they no longer work at the gym.
class SignInRefusal {
  const SignInRefusal._();

  static const String tooManyTriesCode = 'User.TooManyTries';
  static const String leftGymCode = 'User.RemovedFromGym.Forbidden';

  /// Null for any other error.
  static String? of(Object? error, {required bool isArabic}) {
    if (error is! ApiException) return null;
    return switch (error.errorCode) {
      tooManyTriesCode => _wait(_minutesIn(error.message), isArabic),
      leftGymCode => isArabic
          ? 'حسابك مابقاش ضمن الجيم ده. لو لسه شغال فيه، اطلب من إدارة الجيم تضيفك تاني.'
          : 'Your account is no longer part of this gym. If you still work there, ask the gym to add you again.',
      _ => null,
    };
  }

  static String _wait(int minutes, bool isArabic) => isArabic
      ? 'كلمة المرور اتكتبت غلط كذا مرة. استنى ${minutes == 1 ? 'دقيقة' : _minutesAr.of(minutes)} وجرّب تاني.'
      : 'Wrong password too many times. Wait $minutes ${minutes == 1 ? 'minute' : 'minutes'} and try again.';

  static const _minutesAr = ArabicNoun(one: 'دقيقة', two: 'دقيقتين', few: 'دقايق', many: 'دقيقة');

  /// The server says the minutes in its sentence: "… Wait 5 minutes and try again."
  static int _minutesIn(String message) => int.tryParse(RegExp(r'\d+').firstMatch(message)?.group(0) ?? '') ?? 1;
}
