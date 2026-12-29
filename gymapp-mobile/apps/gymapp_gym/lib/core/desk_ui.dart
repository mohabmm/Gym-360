import 'package:flutter/material.dart';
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
  if (n == 1) return 'يوم واحد';
  if (n == 2) return 'يومين';
  return n >= 3 && n <= 10 ? '$n أيام' : '$n يوم';
}

String _amount(double amount) => NumberFormat(amount == amount.roundToDouble() ? '#,##0' : '#,##0.00', 'en').format(amount);

/// «1,800.50 ج.م» / "EGP 1,800.50": to the piaster, never rounded to another sum.
String moneyText(double amount, {required bool isArabic}) => isArabic ? '${_amount(amount)} ج.م' : 'EGP ${_amount(amount)}';

/// An amount in a list of payments: one below zero is money the gym gave back.
String givenBackText(double amount, {required bool isArabic}) {
  if (amount >= 0) return moneyText(amount, isArabic: isArabic);
  final money = moneyText(-amount, isArabic: isArabic);
  return isArabic ? 'رجع للعضو $money' : '$money given back';
}

/// The amount as it is typed in a box: "1800.50", "1800".
String plainAmount(double amount) => _amount(amount).replaceAll(',', '');

/// What is left on a package, remaining first: «باقي حصة واحدة من 3» / "1 of 3 sessions left".
String sessionsLeftText(SessionPackageModel package, {required bool isArabic}) {
  final left = package.remainingSessions;
  final total = package.totalSessions;
  if (left <= 0) return isArabic ? 'خلصت كل الحصص' : 'No sessions left';
  final note = packagesNote(package, isArabic: isArabic);
  if (isArabic) return 'باقي ${sessionsAr(left)} من $total$note';
  return '$left of $total ${total == 1 ? 'session' : 'sessions'} left$note';
}

/// Short form for a list row: «باقي 3 حصص» / "3 left".
String sessionsLeftShort(SessionPackageModel package, {required bool isArabic}) {
  final left = package.remainingSessions;
  if (left <= 0) return isArabic ? 'خلصت الحصص' : 'None left';
  final note = packagesNote(package, isArabic: isArabic);
  return isArabic ? 'باقي ${sessionsAr(left)}$note' : '$left left$note';
}

/// How many running packages were added up into one number (a member who renewed early).
/// Kept beside the package, not in it: the model is the server's and has no field for it.
final _addedUp = Expando<int>('running packages added up');

/// Marks [sum] as [count] running packages added up, so its sessions left say so.
SessionPackageModel addedUpFrom(SessionPackageModel sum, int count) {
  _addedUp[sum] = count;
  return sum;
}

/// « (باقتين)» / " (2 packages)" after a sessions-left number that adds up more than one
/// running package; empty for a single package. Without it «باقي 13 حصة من 24» reads as
/// one 24-session package that nobody sold.
String packagesNote(SessionPackageModel package, {required bool isArabic}) {
  final count = _addedUp[package] ?? 1;
  if (count < 2) return '';
  return isArabic ? ' (${ArabicNoun.packages.of(count)})' : ' ($count packages)';
}

/// Red when nothing is left, amber when running low (the same rule the coach and member see),
/// green otherwise.
Color sessionsLeftColor(SessionPackageModel package) {
  if (package.remainingSessions <= 0) return AppColors.error;
  return package.isRunningLow ? AppColors.warning : AppColors.success;
}

/// «كابتن كريم» / "Coach Karim", also when the desk typed the title into the name.
String coachTitle(String name, {required bool isArabic}) {
  final bare = name.trim().replaceFirst(RegExp(r'^(ال)?كابتن\s+|^(captain|coach)\s+', caseSensitive: false), '');
  return isArabic ? 'كابتن $bare' : 'Coach $bare';
}

/// The price of one session as a number, never rounded into one that does not multiply back
/// to the total: "150" when exact, "≈ 121.7" when not. Empty without sessions.
String perSessionAmount(double total, int sessions) {
  if (sessions <= 0) return '';
  final each = total / sessions;
  final shown = NumberFormat('#,##0.#', 'en').format(each);
  final exact = (double.parse(shown.replaceAll(',', '')) - each).abs() < 0.0001;
  return exact ? shown : '≈ $shown';
}

/// «150 ج.م للحصة» / «≈ 121.7 ج.م للحصة» / "EGP 150 / session".
String perSessionPrice(SessionPackageTemplateModel template, {required bool isArabic}) {
  final amount = perSessionAmount(template.totalPrice, template.sessionCount);
  if (amount.isEmpty) return '';
  return isArabic ? '$amount ج.م للحصة' : 'EGP $amount / session';
}

/// A small rounded label in a soft tint of [color].
class DeskPill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;

  const DeskPill(this.text, {super.key, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    final words = context.wordsIn(color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 14, color: words), const SizedBox(width: 4)],
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(color: words, fontWeight: FontWeight.w700),
          ),
        ),
      ]),
    );
  }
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
          color: onDark ? Colors.white.withValues(alpha: 0.12) : color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: onDark ? Colors.white : context.wordsIn(color), size: 22),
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
          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: context.mutedText, fontWeight: FontWeight.w700),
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
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    // With large text on a small phone the button goes under the sentence.
    return Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Text(text, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      TextButton(onPressed: onRetry, child: Text(isArabic ? 'إعادة المحاولة' : 'Retry')),
    ]);
  }
}

/// Why a window could not be saved, said inside the window: a message at the bottom of the page
/// behind it is dark and half covered.
class FormProblem extends StatefulWidget {
  final String text;

  const FormProblem(this.text, {super.key});

  @override
  State<FormProblem> createState() => _FormProblemState();
}

class _FormProblemState extends State<FormProblem> {
  final _line = GlobalKey();

  /// It is often the last line of a window taller than the phone.
  @override
  void initState() {
    super.initState();
    showProblem(_line);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(widget.text, key: _line, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      );
}
