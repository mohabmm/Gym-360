import 'package:gymapp_core/gymapp_core.dart';

final _arabicLetters = RegExp('[\u0600-\u06FF]');

/// What to tell the coach when an action failed: never the raw exception text.
///
/// A slow or dropped connection gets the shared wording. A request the server refused shows the
/// server's own sentence when it is in the app's language. Anything else shows [ar] / [en], the
/// caller's plain sentence for the action that failed ("could not book the sessions").
String failureText(Object error, {required bool isArabic, required String ar, required String en}) =>
    ConnectionErrorText.of(error, isArabic: isArabic) ?? _serverSentence(error, isArabic) ?? (isArabic ? ar : en);

/// The reason the server gave for refusing a request (4xx), when written in the app's language.
String? _serverSentence(Object error, bool isArabic) {
  if (error is! ApiException) return null;
  final status = error.statusCode ?? 0;
  final message = error.message.trim();
  if (status < 400 || status >= 500 || message.isEmpty) return null;
  return _arabicLetters.hasMatch(message) == isArabic ? message : null;
}
