import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/core/friendly_error.dart';

import '../phone/phone_harness.dart';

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

  for (final (locale, says) in const [
    ('ar', 'حصلت مشكلة. جرّب تاني بعد شوية.'),
    ('en', 'Something went wrong. Please try again in a bit.'),
  ]) {
    testWidgets('a failed action shows the plain words in the language of the screen ($locale)', (tester) async {
      final saveButton = Builder(
        builder: (context) => TextButton(
          onPressed: () => showFriendlyError(context, StateError('No element')),
          child: const Text('save'),
        ),
      );
      await PhoneScene(Scaffold(body: saveButton), locale: Locale(locale)).show(tester, Phone.iphone);

      await tester.tap(find.text('save'));
      await tester.pump();

      expect(find.descendant(of: find.byType(SnackBar), matching: find.text(says)), findsOneWidget);
    });
  }

  // Eleven screens did: "ApiException(500): ..." in a snackbar after a failed save.
  test('no screen puts the text of an exception in a snackbar', () {
    final rawError = RegExp(r"Text\(\s*(?:(?:e|err|error)\.toString\(\)|'\$\{?(?:e|err|error)\}?')\s*\)");
    final offenders = [
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') && rawError.hasMatch(file.readAsStringSync())) file.path,
    ];

    expect(offenders, isEmpty);
  });

  test('no internet keeps the shared connection wording', () {
    const offline = ApiException(message: 'x', errorCode: ConnectionErrorText.networkCode);

    expect(friendlyError(offline, isArabic: true), ConnectionErrorText.offline(isArabic: true));
    expect(friendlyError(offline, isArabic: false), ConnectionErrorText.offline(isArabic: false));
  });

  test('a member of a suspended gym is told so, not that something went wrong', () {
    expect(friendlyError(const GymSuspendedException(), isArabic: true), 'التطبيق مش شغال في الجيم بتاعك دلوقتي. كلّم إدارة الجيم.');
    expect(friendlyError(const GymSuspendedException(), isArabic: false), "The app is not running at your gym right now. Please ask the gym.");
  });
}
