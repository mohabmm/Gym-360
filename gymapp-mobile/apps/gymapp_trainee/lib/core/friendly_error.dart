import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// What a failed action says to the member: plain words in their language, never the text of
/// the exception. A slow or unreachable server gets the shared connection wording.
String friendlyError(Object error, {required bool isArabic}) =>
    ConnectionErrorText.of(error, isArabic: isArabic) ??
    GymSuspendedException.textOf(error, isArabic: isArabic) ??
    (error is ApiException && error.errorCode == 'NOT_A_MEMBER_OF_GYM' ? notInTheGym(isArabic: isArabic) : null) ??
    ConnectionErrorText.fromText(error.toString(), isArabic: isArabic) ??
    (isArabic ? 'حصلت مشكلة. جرّب تاني بعد شوية.' : 'Something went wrong. Please try again in a bit.');

/// The desk took this member off the gym's list.
String notInTheGym({required bool isArabic}) => isArabic
    ? 'عضويتك في الجيم مش شغالة دلوقتي. لو ده غلط، أو للرجوع للتمرين، كلّم الاستقبال.'
    : 'Your gym membership is not active. If this is a mistake, or you want to come back, ask reception.';

/// Shows [friendlyError] for [error] in a snackbar, in the screen's language.
void showFriendlyError(BuildContext context, Object error) => errorTeller(context)(error);

/// [showFriendlyError] for later: it still works once the screen that asked for it is gone.
void Function(Object error) errorTeller(BuildContext context) {
  final isArabic = Localizations.localeOf(context).languageCode == 'ar';
  final messenger = ScaffoldMessenger.of(context);
  return (error) => messenger.showSnackBar(SnackBar(content: Text(friendlyError(error, isArabic: isArabic))));
}
