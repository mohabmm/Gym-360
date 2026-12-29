import 'package:intl/intl.dart' hide TextDirection;

import '../models/session_model.dart';
import '../models/session_package_model.dart';
import '../utils/arabic_counts.dart';

/// What the desk put right stays readable for everybody, in one line: what was done, who did it and
/// when. The desk adds the money, the name and the reason to it.

/// «29 ديسمبر» / "29 Dec", with the year only when it is another one.
String correctionDay(DateTime day, {required bool isArabic, DateTime? now}) {
  final isThisYear = day.year == (now ?? DateTime.now()).year;
  return DateFormat(isThisYear ? 'd MMM' : 'd MMM yyyy', isArabic ? 'ar' : 'en').format(day);
}

/// «اتلغى الباقي · 7 حصص · 29 ديسمبر» / "The rest was cancelled · 7 sessions · 29 Dec".
String cancelledRestText(SessionPackageModel package, {required bool isArabic}) {
  final count = package.cancelledSessions;
  return [
    package.wasNeverUsed
        ? (isArabic ? 'الباقة اتلغت' : 'The package was cancelled')
        : (isArabic ? 'اتلغى الباقي' : 'The rest was cancelled'),
    isArabic ? sessionsAr(count) : '$count ${count == 1 ? 'session' : 'sessions'}',
    if (package.cancelledAt case final day?) correctionDay(day, isArabic: isArabic),
  ].join(' · ');
}

/// «اترجّعت · الاستقبال · 29 ديسمبر»; with a name when the server gives one (the desk).
String takenBackText(SessionTakenBackModel back, {required bool isArabic}) {
  final who = back.byName?.trim();
  return [
    isArabic ? 'اترجّعت' : 'Taken back',
    if (who != null && who.isNotEmpty)
      '\u2068$who\u2069'
    else if (back.byCoach)
      isArabic ? 'الكابتن' : 'the coach'
    else
      isArabic ? 'الاستقبال' : 'the front desk',
    if (back.at case final day?) correctionDay(day, isArabic: isArabic),
  ].join(' · ');
}

/// «السبب: اتسجلت لعضو تاني», or the member's own words after an objection; null when none was given.
String? takenBackReason(SessionTakenBackModel back, {required bool isArabic}) {
  final words = back.reason?.trim() ?? '';
  if (back.afterObjection) {
    final said = isArabic ? 'بعد اعتراض العضو' : 'After the member objected';
    return words.isEmpty ? said : '$said: $words';
  }
  if (words.isEmpty) return null;
  return isArabic ? 'السبب: $words' : 'Reason: $words';
}
