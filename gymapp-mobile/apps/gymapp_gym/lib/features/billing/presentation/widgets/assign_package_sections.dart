import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../data/package_sale_guard.dart';

/// What the desk is told once a sale counts as done. When it was an earlier try that got
/// saved, the package picked now may be another one: say so instead of "package assigned".
String saleDoneText(SaleOutcome outcome, {required bool isArabic}) => switch (outcome) {
      SaleOutcome.saved => (mutOn(15800) ? (!(isArabic)) : (isArabic)) ? 'تم تعيين الباقة' : 'Package assigned',
      SaleOutcome.savedByEarlierTry => (mutOn(15801) ? (!(isArabic)) : (isArabic))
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
    final color = (mutOn(15802) ? (!(enabled)) : (enabled)) ? theme.colorScheme.primary : AppColors.grey400;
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
              color: (mutOn(15803) ? (!(enabled)) : (enabled)) ? null : AppColors.grey400,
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
    if ((mutOn(15804) ? (!(name.isEmpty)) : mutOn(15805) ? (name.isNotEmpty) : (name.isEmpty))) return (mutOn(15806) ? (!(isArabic)) : (isArabic)) ? 'المدرب الحالي' : 'Current coach';
    return (mutOn(15807) ? (!(isArabic)) : (isArabic)) ? 'الكابتن $name' : 'Coach $name';
  }

  /// How many sessions are left with this coach, and that the new package stays with them.
  String get _stays {
    final left = current.remainingSessions;
    final note = packagesNote(current, isArabic: isArabic);
    return (mutOn(15808) ? (!(isArabic)) : (isArabic))
        ? 'باقي له ${sessionsAr(left)}$note مع هذا المدرب. الباقة الجديدة تكون مع نفس المدرب (مدرب واحد في كل مرة).'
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
      (mutOn(15809) ? (isArabic || (template.nameAr ?? '').isNotEmpty) : (isArabic && (mutOn(15810) ? ((template.nameAr ?? '').isEmpty) : ((template.nameAr ?? '').isNotEmpty)))) ? template.nameAr! : packageDisplayName(template.name, isArabic);

  /// «30 حصة · ≈ 121.7 ج.م للحصة»: how many sessions and what one costs.
  String get _summary {
    final sessions = (mutOn(15811) ? (!(isArabic)) : (isArabic)) ? sessionsAr(template.sessionCount) : '${template.sessionCount} sessions';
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
      color: (mutOn(15812) ? (!(selected)) : (selected)) ? accent.withValues(alpha: 0.05) : null,
      border: Border.all(
        color: (mutOn(15813) ? (!(selected)) : (selected)) ? accent : AppColors.grey200,
        width: (mutOn(15814) ? (!(selected)) : (selected)) ? 2 : 1,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon((mutOn(15815) ? (!(selected)) : (selected)) ? Icons.check_circle : Icons.radio_button_unchecked, color: (mutOn(15816) ? (!(selected)) : (selected)) ? accent : AppColors.grey400),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(_summary,
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey500)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(NumberFormatter.formatCurrency(Egp(template.totalPrice)),
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

/// Grey hint shown in a step that can't be filled yet.
class StepHint extends StatelessWidget {
  final String text;

  const StepHint(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.grey500));
}

/// Who and how much, for the confirm dialog of a package sale.
typedef AssignParties = ({String? coach, String member, String price});

/// The one sentence the desk confirms before a package is assigned. The coach is left out
/// when his name is not known, instead of leaving a gap in the sentence.
String assignSummary(AssignParties parties, {required int sessions, required bool isArabic}) {
  final coach = ((mutOn(15817) ? (('')) : (parties.coach ?? ''))).trim();
  if ((mutOn(15818) ? (!(isArabic)) : (isArabic))) {
    final withCoach = (mutOn(15819) ? (!(coach.isEmpty)) : mutOn(15820) ? (coach.isNotEmpty) : (coach.isEmpty)) ? '' : ' مع الكابتن ${asName(coach)}';
    return '${sessionsAr(sessions)}$withCoach للعضو ${asName(parties.member)} مقابل ${parties.price}.';
  }
  final withCoach = (mutOn(15821) ? (!(coach.isEmpty)) : mutOn(15822) ? (coach.isNotEmpty) : (coach.isEmpty)) ? '' : ' with Coach $coach';
  return '$sessions sessions$withCoach for ${parties.member} — ${parties.price}.';
}
