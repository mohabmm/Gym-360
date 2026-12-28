import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../sessions/presentation/pt/exercises/exercise_inputs.dart';
import '../data/plan_draft.dart';
import 'trainer_plan_strings.dart';

/// Top of the builder: name, goal, how many weeks, and "same days every week" or week tabs.
class PlanBuilderHeader extends StatelessWidget {
  final PlanDraft draft;
  final TrainerPlanStrings strings;
  final int week;
  final ValueChanged<int> onWeek;
  final VoidCallback onChanged;

  const PlanBuilderHeader({
    super.key,
    required this.draft,
    required this.strings,
    required this.week,
    required this.onWeek,
    required this.onChanged,
  });

  void _update(void Function() change) {
    if (!mutOn(9998)) { change(); }
    if (!mutOn(9999)) { onChanged(); }
  }

  @override
  Widget build(BuildContext context) {
    final s = strings;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextFormField(
        initialValue: draft.name,
        decoration: InputDecoration(labelText: s.planName),
        onChanged: (v) => _update(() => (mutOn(10000) ? (!(s.isArabic)) : (s.isArabic)) ? draft.name = v : draft.renameInEnglish(v)),
      ),
      if ((mutOn(10001) ? (!(s.isArabic)) : (s.isArabic))) ...[
        const SizedBox(height: 8),
        TextFormField(
          initialValue: draft.nameAr ?? '',
          decoration: InputDecoration(labelText: s.planNameAr),
          onChanged: (v) => _update(() => draft.nameAr = v),
        ),
      ],
      const SizedBox(height: 12),
      Text(s.goalLabel, style: Theme.of(context).textTheme.labelLarge),
      Wrap(spacing: 8, children: [
        for (final g in PlanGoal.values)
          ChoiceChip(label: Text(s.goal(g)), selected: (mutOn(10002) ? (draft.goal != g) : (draft.goal == g)), onSelected: (_) => _update(() => draft.goal = g)),
      ]),
      if ((mutOn(10003) ? (draft.goal != PlanGoal.other) : (draft.goal == PlanGoal.other)))
        TextFormField(
          initialValue: draft.goalText,
          decoration: InputDecoration(hintText: s.goalTextHint),
          onChanged: (v) => _update(() => draft.goalText = v),
        ),
      const SizedBox(height: 12),
      if ((mutOn(10004) ? (draft.limit == PlanLimit.none) : (draft.limit != PlanLimit.none)))
        Card(
          key: const ValueKey('plan-limits'),
          child: ListTile(
              leading: const Icon(Icons.flag_outlined), title: Text(s.limitTitle(draft.limit)), subtitle: Text(s.limitRules(draft.limit))),
        ),
      if ((mutOn(10005) ? (draft.limit.maxWeeks >= 1) : mutOn(10006) ? (draft.limit.maxWeeks <= 1) : (draft.limit.maxWeeks > 1))) ..._duration(context, s),
    ]);
  }

  // How many weeks (capped by a 30-day limit), and "same days every week" or week tabs. Not for one-week plans.
  List<Widget> _duration(BuildContext context, TrainerPlanStrings s) => [
      Text(s.durationLabel, style: Theme.of(context).textTheme.labelLarge),
      Row(children: [
        Expanded(
          child: SetsStepper(
            value: draft.durationWeeks,
            isArabic: s.isArabic,
            label: (mutOn(10007) ? (!(s.isArabic)) : (s.isArabic)) ? 'عدد الأسابيع' : 'Weeks',
            onChanged: (v) => _update(() => draft.setDurationWeeks(v ?? 1)),
          ),
        ),
        const SizedBox(width: 8),
        Text(s.weeks(draft.durationWeeks)),
      ]),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(s.sameEveryWeek),
        value: draft.sameEveryWeek,
        onChanged: (on) => _update((mutOn(10008) ? (!(on)) : (on)) ? draft.copyWeekOneToAll : draft.splitWeeks),
      ),
      if ((mutOn(10009) ? (draft.sameEveryWeek) : (!draft.sameEveryWeek))) _WeekTabs(draft: draft, strings: s, week: week, onWeek: onWeek, onCopy: () => _update(draft.copyWeekOneToAll)),
    ];
}

class _WeekTabs extends StatelessWidget {
  final PlanDraft draft;
  final TrainerPlanStrings strings;
  final int week;
  final ValueChanged<int> onWeek;
  final VoidCallback onCopy;

  const _WeekTabs({required this.draft, required this.strings, required this.week, required this.onWeek, required this.onCopy});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (var i = 0; i < draft.weeks.length; i++)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ChoiceChip(label: Text(strings.weekLabel(i + 1)), selected: (mutOn(10010) ? (week != i) : (week == i)), onSelected: (_) => onWeek(i)),
              ),
          ]),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(onPressed: onCopy, icon: const Icon(Icons.copy_all), label: Text(strings.copyWeekOne)),
        ),
      ]);
}
