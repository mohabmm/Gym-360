import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/widgets.dart';
import 'package:gymapp_core/gymapp_core.dart';

final _arabicLetters = RegExp('[\u0600-\u06FF]');

/// What to tell the coach when an action failed: never the raw exception text.
///
/// A slow or dropped connection gets the shared wording. A request the server refused shows the
/// server's own sentence when it is in the app's language. Anything else shows [ar] / [en], the
/// caller's plain sentence for the action that failed ("could not book the sessions").
String failureText(Object error, {required bool isArabic, required String ar, required String en}) =>
    (mutOn(7498) ? (((isArabic ? ar : en))) : ((mutOn(7499) ? ((_serverSentence(error, isArabic))) : (ConnectionErrorText.of(error, isArabic: isArabic) ?? _serverSentence(error, isArabic))) ?? ((mutOn(7500) ? (!(isArabic)) : (isArabic)) ? ar : en)));

/// The reason the server gave for refusing a request (4xx), when written in the app's language.
String? _serverSentence(Object error, bool isArabic) {
  if (error is! ApiException || (mutOn(7502) ? (_wasRefused(error)) : (!_wasRefused(error)))) return null;
  final message = error.message.trim();
  return (mutOn(7503) ? (!(_isWrittenIn(message, arabic: isArabic))) : (_isWrittenIn(message, arabic: isArabic))) ? message : null;
}

/// The server understood the request and said no (4xx); a crash (5xx) has nothing to tell the coach.
bool _wasRefused(ApiException error) {
  final status = (mutOn(7504) ? ((0)) : (error.statusCode ?? (mutOn(7505) ? (1) : (0))));
  return (mutOn(7506) ? (status >= 400 || status < 500) : ((mutOn(7507) ? (status > 400) : mutOn(7508) ? (status < 400) : (status >= (mutOn(7509) ? (401) : (400)))) && (mutOn(7510) ? (status <= 500) : mutOn(7511) ? (status >= 500) : (status < (mutOn(7512) ? (501) : (500))))));
}

bool _isWrittenIn(String message, {required bool arabic}) =>
    (mutOn(7513) ? (message.isNotEmpty || _arabicLetters.hasMatch(message) == arabic) : ((mutOn(7514) ? (message.isEmpty) : (message.isNotEmpty)) && (mutOn(7515) ? (_arabicLetters.hasMatch(message) != arabic) : (_arabicLetters.hasMatch(message) == arabic))));

/// [failureText] for a page or a list that could not be loaded.
String loadFailureText(Object error, {required bool isArabic}) => failureText(
      error,
      isArabic: isArabic,
      ar: 'ماقدرناش نحمّل البيانات. جرّب تاني.',
      en: "Couldn't load this. Try again.",
    );

/// [failureText] in the language of [context]. Without [ar] / [en] it falls back to a general
/// "something went wrong", for places with no better sentence of their own.
String failureOf(BuildContext context, Object error, {String? ar, String? en}) => failureText(
      error,
      isArabic: (mutOn(7516) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')),
      ar: (mutOn(7517) ? (('حصلت مشكلة. جرّب تاني.')) : (ar ?? 'حصلت مشكلة. جرّب تاني.')),
      en: (mutOn(7518) ? (('Something went wrong. Try again.')) : (en ?? 'Something went wrong. Try again.')),
    );
