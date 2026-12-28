import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// What a failed action says to the member: plain words in their language, never the text of
/// the exception. A slow or unreachable server gets the shared connection wording.
String friendlyError(Object error, {required bool isArabic}) =>
    ConnectionErrorText.of(error, isArabic: isArabic) ??
    GymSuspendedException.textOf(error, isArabic: isArabic) ??
    ConnectionErrorText.fromText(error.toString(), isArabic: isArabic) ??
    (isArabic ? 'حصلت مشكلة. جرّب تاني بعد شوية.' : 'Something went wrong. Please try again in a bit.');

/// Shows [friendlyError] for [error] in a snackbar, in the screen's language.
void showFriendlyError(BuildContext context, Object error) {
  final isArabic = Localizations.localeOf(context).languageCode == 'ar';
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(error, isArabic: isArabic))));
}
