import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:meta/meta.dart';

import 'member_app.dart';

/// Opens the app in Arabic, then in English, and runs [body] in both: it opens what is behind a tap
/// (a sheet, a question) and [expectOneLanguage] reads it. [given] sets the server up first.
@isTest
void memberTestInBothLanguages(
  String description,
  Future<void> Function(WidgetTester, MemberApp, bool isArabic) body, {
  void Function(MemberApp app)? given,
}) {
  for (final (language, name) in const [('ar', 'Arabic'), ('en', 'English')]) {
    memberTest('$description ($name)', (tester, app) async {
      given?.call(app);
      await app.open(tester, language: language);
      await body(tester, app, language == 'ar');
    });
  }
}

/// All of the screen, and what is open over it, is in the member's language.
void expectOneLanguage(WidgetTester tester, MemberApp app, {String? reason}) =>
    expect(problemsOn(tester, app).join('\n'), isEmpty, reason: reason);

/// What a screen shows for something it does not have.
final _noValue = RegExp(r'\bnull\b|\bNaN\b|Infinity|Instance of');

/// What is wrong on the open screen: a wait that never ends, a missing value shown as "null", or
/// words of the other language.
Iterable<String> problemsOn(WidgetTester tester, MemberApp app) sync* {
  final words = app.isArabic ? _Words.arabic : _Words.english;
  if (find.byType(CircularProgressIndicator).evaluate().isNotEmpty) yield 'still loading';
  final initials = find.descendant(of: find.byType(AvatarWidget), matching: find.byType(RichText)).evaluate().toSet();
  final texts = find.byType(RichText).evaluate().where((e) => !initials.contains(e));
  yield* texts
      .map((e) => (e.widget as RichText).text.toPlainText())
      .where((text) => _noValue.hasMatch(text) || words.areWrong(text, app.server));
}

/// The language a screen must be in: what the gym typed (names, notes) may be in any.
class _Words {
  final RegExp otherLanguage;
  final List<Pattern> allowed;

  const _Words._(this.otherLanguage, this.allowed);

  /// The code in brackets under an error is for whoever helps the member.
  static final arabic =
      _Words._(RegExp('[A-Za-z]{2,}'), [RegExp(r'\([A-Z_]+\)'), 'InBody', 'QR', 'RPE', 'BMI', 'English']);
  static final english = _Words._(RegExp('[\u0600-\u06FF]'), ['العربية']);

  bool areWrong(String text, GymServer server) {
    var left = text;
    for (final known in [...allowed, ..._typed(server.answers.values)]) {
      left = left.replaceAll(known, '');
    }
    return otherLanguage.hasMatch(left);
  }

  /// Every text in the server's answers, the longest first.
  static List<String> _typed(Object? answer) => (_texts(answer).toSet().toList())..sort((a, b) => b.length.compareTo(a.length));

  static Iterable<String> _texts(Object? value) sync* {
    if (value is String && value.length > 2 && value != 'EGP') yield value;
    if (value is Map) yield* value.values.expand(_texts);
    if (value is Iterable) yield* value.expand(_texts);
  }
}
