import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/friendly_error.dart';
import 'package:gymapp_trainee/features/scheduling/presentation/screens/book_session_screen.dart';

void main() {
  const taken = ApiException(message: 'Session already booked', statusCode: 409, errorCode: 'Scheduling.SessionAlreadyBooked');

  // "Try again in a bit" never helps here: the time stays taken.
  for (final (isArabic, says) in const [
    (true, 'الميعاد ده اتحجز. اختار ميعاد تاني.'),
    (false, 'This time was just taken. Pick another.'),
  ]) {
    test('a time someone else just took tells the member to pick another (${isArabic ? 'ar' : 'en'})', () {
      expect(bookingFailureText(taken, isArabic: isArabic), says);
      expect(bookingFailureText(taken, isArabic: isArabic), isNot(contains(taken.message)));
    });
  }

  test('any other booking failure keeps the usual plain wording', () {
    const broken = ApiException(message: 'Internal error', statusCode: 500);

    expect(bookingFailureText(broken, isArabic: true), friendlyError(broken, isArabic: true));
  });
}
