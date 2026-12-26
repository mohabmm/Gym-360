import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/friendly_error.dart';

void main() {
  final failures = <String, Object>{
    'a refusal by the server': const ApiException(message: 'Sequence contains no elements', statusCode: 500),
    'a crash in the app': StateError('Bad state: No element'),
    'a format problem': const FormatException('Unexpected character at 1'),
  };
  for (final MapEntry(key: what, value: error) in failures.entries) {
    test('$what is told in plain words in both languages, never as the exception text', () {
      expect(friendlyError(error, isArabic: true), 'حصلت مشكلة. جرّب تاني بعد شوية.');
      expect(friendlyError(error, isArabic: false), 'Something went wrong. Please try again in a bit.');
    });
  }

  test('no internet keeps the shared connection wording', () {
    const offline = ApiException(message: 'x', errorCode: ConnectionErrorText.networkCode);

    expect(friendlyError(offline, isArabic: true), ConnectionErrorText.offline(isArabic: true));
    expect(friendlyError(offline, isArabic: false), ConnectionErrorText.offline(isArabic: false));
  });
}
