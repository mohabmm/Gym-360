import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../sale_draft.dart' show kAssignPaymentMethods;
import '../../data/package_sale_guard.dart';

/// What the desk is told once a sale counts as done. When it was an earlier try that got
/// saved, the package picked now may be another one: say so instead of "package assigned".
String saleDoneText(SaleOutcome outcome, {required bool isArabic}) => switch (outcome) {
      SaleOutcome.saved => isArabic ? 'اتباعت الباقة' : 'Package sold',
      SaleOutcome.savedByEarlierTry => isArabic
          ? 'المحاولة الأولى اتسجلت بالفعل. راجع باقة العضو قبل ما تبيع تاني.'
          : 'The first try was already saved. Check the member\'s package before selling again.',
    };

/// "1  Member" — numbered step title; greyed out until the previous step is done.
class StepTitle extends StatelessWidget {
  final int number;
  final String title;
  final bool enabled;

  const StepTitle({super.key, required this.number, required this.title, this.enabled = true});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = enabled ? theme.colorScheme.primary : AppColors.grey400;
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Row(children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: color,
          child: Text('$number', style: const TextStyle(color: AppColors.white, fontSize: 12)),
        ),
        const SizedBox(width: 8),
        Text(title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: enabled ? null : AppColors.grey400,
            )),
      ]),
    );
  }
}

/// The member's current coach: a new package stays with them (one coach at a time).
class LockedCoachTile extends StatelessWidget {
  final SessionPackageModel current;

  /// The coach's name when the screen knows it; the tile says "current coach" otherwise.
  final String? coachName;
  final bool isArabic;

  const LockedCoachTile({super.key, required this.current, this.coachName, required this.isArabic});

  String get _title {
    final name = (coachName ?? current.trainerName ?? '').trim();
    if (name.isEmpty) return isArabic ? 'المدرب الحالي' : 'Current coach';
    return coachTitle(name, isArabic: isArabic);
  }

  /// How many sessions are left with this coach, and that the new package stays with them.
  String get _stays {
    final left = current.remainingSessions;
    final note = packagesNote(current, isArabic: isArabic);
    return isArabic
        ? 'باقي ${sessionsAr(left)}$note مع هذا المدرب. الباقة الجديدة تكون مع نفس المدرب (مدرب واحد في كل مرة).'
        : '$left sessions left$note with this coach. The new package stays with the same coach (one coach at a time).';
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: const ValueKey('locked-coach'),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.lock_outline),
        title: Text(_title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(_stays),
      ),
    );
  }
}

/// One package template as a selectable card: name, sessions, per-session and total price.
class TemplateCard extends StatelessWidget {
  final SessionPackageTemplateModel template;
  final bool selected;
  final bool isArabic;
  final VoidCallback onTap;

  const TemplateCard({
    super.key,
    required this.template,
    required this.selected,
    required this.isArabic,
    required this.onTap,
  });

  String get _name =>
      isArabic && (template.nameAr ?? '').isNotEmpty ? template.nameAr! : packageDisplayName(template.name, isArabic);

  /// «30 حصة · ≈ 121.7 ج.م للحصة»: how many sessions and what one costs.
  String get _summary {
    final sessions = isArabic ? sessionsAr(template.sessionCount) : '${template.sessionCount} sessions';
    return '$sessions · ${perSessionPrice(template, isArabic: isArabic)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return AppCard(
      key: ValueKey('template-${template.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      color: selected ? accent.withValues(alpha: 0.05) : null,
      border: Border.all(
        color: selected ? accent : AppColors.grey200,
        width: selected ? 2 : 1,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked, color: selected ? accent : AppColors.grey400),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(_summary,
                    style: theme.textTheme.bodySmall?.copyWith(color: context.mutedText)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(moneyText(template.totalPrice, isArabic: isArabic),
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

/// "Paid: Cash", or that the package is not paid yet, for the confirm question.
String paidByText(String? method, {required bool isArabic}) {
  final (ar, en) = kAssignPaymentMethods[method] ?? ('لسه ما دفعش', 'not yet');
  return isArabic ? 'الدفع: $ar' : 'Paid: $en';
}

/// How the member paid for the package, or "not yet": then no money is recorded with the sale.
class PaidByField extends StatelessWidget {
  final String? value;
  final bool isArabic;
  final ValueChanged<String?> onChanged;

  const PaidByField({super.key, required this.value, required this.isArabic, required this.onChanged});

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String?>(
        key: const ValueKey('paid-by'),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: isArabic ? 'طريقة الدفع' : 'Payment method'),
        items: [
          for (final MapEntry(key: method, value: (ar, en)) in kAssignPaymentMethods.entries)
            DropdownMenuItem(value: method, child: Text(isArabic ? ar : en)),
          DropdownMenuItem(child: Text(isArabic ? 'لسه ما دفعش' : 'Not paid yet')),
        ],
        onChanged: onChanged,
      );
}

/// Grey hint shown in a step that can't be filled yet.
class StepHint extends StatelessWidget {
  final String text;

  const StepHint(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.mutedText));
}

/// Who and how much, for the confirm dialog of a package sale.
/// No price for sessions that are free.
typedef AssignParties = ({String? coach, String member, String? price});

/// The one sentence the desk confirms before a package is assigned. The coach is left out
/// when his name is not known, instead of leaving a gap in the sentence.
String assignSummary(AssignParties parties, {required int sessions, required bool isArabic}) {
  final coach = (parties.coach ?? '').trim();
  if (isArabic) {
    final withCoach = coach.isEmpty ? '' : ' مع ${asName(coachTitle(coach, isArabic: true))}';
    return '${sessionsAr(sessions)}$withCoach للعضو ${asName(parties.member)}${parties.price == null ? '' : ' مقابل ${parties.price}'}.';
  }
  final withCoach = coach.isEmpty ? '' : ' with ${coachTitle(coach, isArabic: false)}';
  return '$sessions sessions$withCoach for ${parties.member}${parties.price == null ? '' : ' — ${parties.price}'}.';
}
