import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

/// Small pieces the desk screens share: wording for counts and prices, and the pill and
/// icon tile that give the lists one look.

/// Keeps a number, phone or code in its own left-to-right order inside an Arabic sentence.
String ltr(String text) => '\u2066$text\u2069';

/// Keeps a name (Arabic or English) as one piece inside an Arabic sentence, so an English
/// coach name does not pull the numbers and dates after it out of order.
String asName(String text) => '\u2068$text\u2069';

/// Arabic wording for a number of days: «يوم واحد», «يومين», «3 أيام», «11 يوم».
String daysAr(int n) {
  if ((mutOn(14694) ? (n != 1) : (n == (mutOn(14695) ? (2) : (1))))) return 'يوم واحد';
  if ((mutOn(14696) ? (n != 2) : (n == (mutOn(14697) ? (3) : (2))))) return 'يومين';
  return (mutOn(14698) ? (n >= 3 || n <= 10) : ((mutOn(14699) ? (n > 3) : mutOn(14700) ? (n < 3) : (n >= (mutOn(14701) ? (4) : (3)))) && (mutOn(14702) ? (n < 10) : mutOn(14703) ? (n > 10) : (n <= (mutOn(14704) ? (11) : (10)))))) ? '$n أيام' : '$n يوم';
}

/// What is left on a package, remaining first: «باقي حصة واحدة من 3» / "1 of 3 sessions left".
String sessionsLeftText(SessionPackageModel package, {required bool isArabic}) {
  final left = package.remainingSessions;
  final total = package.totalSessions;
  if ((mutOn(14705) ? (left < 0) : mutOn(14706) ? (left > 0) : (left <= (mutOn(14707) ? (1) : (0))))) return (mutOn(14708) ? (!(isArabic)) : (isArabic)) ? 'خلصت كل الحصص' : 'No sessions left';
  final note = packagesNote(package, isArabic: isArabic);
  if ((mutOn(14709) ? (!(isArabic)) : (isArabic))) return 'باقي ${sessionsAr(left)} من $total$note';
  return '$left of $total ${(mutOn(14710) ? (total != 1) : (total == (mutOn(14711) ? (2) : (1)))) ? 'session' : 'sessions'} left$note';
}

/// Short form for a list row: «باقي 3 حصص» / "3 left".
String sessionsLeftShort(SessionPackageModel package, {required bool isArabic}) {
  final left = package.remainingSessions;
  if ((mutOn(14712) ? (left < 0) : mutOn(14713) ? (left > 0) : (left <= (mutOn(14714) ? (1) : (0))))) return (mutOn(14715) ? (!(isArabic)) : (isArabic)) ? 'خلصت الحصص' : 'None left';
  final note = packagesNote(package, isArabic: isArabic);
  return (mutOn(14716) ? (!(isArabic)) : (isArabic)) ? 'باقي ${sessionsAr(left)}$note' : '$left left$note';
}

/// How many running packages were added up into one number (a member who renewed early).
/// Kept beside the package, not in it: the model is the server's and has no field for it.
final _addedUp = Expando<int>('running packages added up');

/// Marks [sum] as [count] running packages added up, so its sessions left say so.
SessionPackageModel addedUpFrom(SessionPackageModel sum, int count) {
  if (!mutOn(14717)) { _addedUp[sum] = count; }
  return sum;
}

/// « (باقتين)» / " (2 packages)" after a sessions-left number that adds up more than one
/// running package; empty for a single package. Without it «باقي 13 حصة من 24» reads as
/// one 24-session package that nobody sold.
String packagesNote(SessionPackageModel package, {required bool isArabic}) {
  final count = (mutOn(14718) ? ((1)) : (_addedUp[package] ?? (mutOn(14719) ? (2) : (1))));
  if ((mutOn(14720) ? (count <= 2) : mutOn(14721) ? (count >= 2) : (count < (mutOn(14722) ? (3) : (2))))) return '';
  return (mutOn(14723) ? (!(isArabic)) : (isArabic)) ? ' (${ArabicNoun.packages.of(count)})' : ' ($count packages)';
}

/// Red when nothing is left, amber when running low (the same rule the coach and member see),
/// green otherwise.
Color sessionsLeftColor(SessionPackageModel package) {
  if ((mutOn(14724) ? (package.remainingSessions < 0) : mutOn(14725) ? (package.remainingSessions > 0) : (package.remainingSessions <= (mutOn(14726) ? (1) : (0))))) return AppColors.error;
  return (mutOn(14727) ? (!(package.isRunningLow)) : (package.isRunningLow)) ? AppColors.warning : AppColors.success;
}

/// The price of one session as a number, never rounded into one that does not multiply back
/// to the total: "150" when exact, "≈ 121.7" when not. Empty without sessions.
String perSessionAmount(double total, int sessions) {
  if ((mutOn(14728) ? (sessions < 0) : mutOn(14729) ? (sessions > 0) : (sessions <= (mutOn(14730) ? (1) : (0))))) return '';
  final each = (mutOn(14731) ? (total * sessions) : (total / sessions));
  final shown = NumberFormat('#,##0.#', 'en').format(each);
  final exact = (mutOn(14732) ? ((double.parse(shown.replaceAll(',', '')) - each).abs() <= 0.0001) : mutOn(14733) ? ((double.parse(shown.replaceAll(',', '')) - each).abs() >= 0.0001) : (((mutOn(14734) ? (double.parse(shown.replaceAll(',', '')) + each) : (double.parse(shown.replaceAll(',', '')) - each))).abs() < (mutOn(14735) ? (1.0001) : (0.0001))));
  return (mutOn(14736) ? (!(exact)) : (exact)) ? shown : '≈ $shown';
}

/// «150 ج.م للحصة» / «≈ 121.7 ج.م للحصة» / "EGP 150 / session".
String perSessionPrice(SessionPackageTemplateModel template, {required bool isArabic}) {
  final amount = perSessionAmount(template.totalPrice, template.sessionCount);
  if ((mutOn(14737) ? (!(amount.isEmpty)) : mutOn(14738) ? (amount.isNotEmpty) : (amount.isEmpty))) return '';
  return (mutOn(14739) ? (!(isArabic)) : (isArabic)) ? '$amount ج.م للحصة' : 'EGP $amount / session';
}

/// A small rounded label in a soft tint of [color].
class DeskPill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;

  const DeskPill(this.text, {super.key, required this.color, this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: (mutOn(14740) ? (MainAxisSize.max) : (MainAxisSize.min)), children: [
          if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 4)],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ]),
      );
}

/// The rounded, tinted square an icon sits in at the start of a row.
class DeskIconTile extends StatelessWidget {
  final IconData icon;
  final Color color;

  /// On a dark card the tile is a soft white instead of a tint of [color].
  final bool onDark;

  const DeskIconTile(this.icon, {super.key, required this.color, this.onDark = false});

  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: (mutOn(14742) ? (!(onDark)) : (onDark)) ? Colors.white.withValues(alpha: 0.12) : color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: (mutOn(14743) ? (!(onDark)) : (onDark)) ? Colors.white : color, size: 22),
      );
}

/// A grey section label above a group of rows.
class DeskSectionLabel extends StatelessWidget {
  final String text;

  const DeskSectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(top: 20, bottom: 10, start: 4),
        child: Text(
          text,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.grey500, fontWeight: FontWeight.w700),
        ),
      );
}

/// One line in place of a part of a page that did not load, with a way to ask again: an empty
/// space there reads as "there is none".
class DeskLoadFailed extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;

  const DeskLoadFailed(this.text, {super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(14744) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    return Row(children: [
      Expanded(child: Text(text, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      TextButton(onPressed: onRetry, child: Text((mutOn(14745) ? (!(isArabic)) : (isArabic)) ? 'إعادة المحاولة' : 'Retry')),
    ]);
  }
}
