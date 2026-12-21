import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/sessions/presentation/screens/live_session_screen.dart';

void main() {
  const backend =
      'Session can only be started within 30 minutes of the scheduled time (2026-12-21T18:00:00). Enable the gym override.';

  test('uses the gym window from the backend message', () {
    expect(tooEarlyMessage(backend, isArabic: false), contains('up to 30 minutes'));
    expect(tooEarlyMessage(backend, isArabic: true), contains('30 دقيقة'));
  });

  test('falls back to a plain message without a number', () {
    final message = tooEarlyMessage('Too early', isArabic: false);
    expect(message, contains('closer to its scheduled time'));
    expect(message, isNot(contains('15')));
  });
}
