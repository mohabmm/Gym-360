import 'package:flutter/material.dart';

import '../data/plan_draft.dart';
import 'trainer_plan_strings.dart';

/// The length a client's plan gets. A program or template runs for its own length as far as the gym
/// allows, a plan from scratch for one week, unless the coach [picked] a length for all of them.
class PlanLengthChoice {
  /// What the gym lets the coach give, shortest first. Empty: the length is not the coach's to pick.
  final List<PlanLimit> allowed;
  final PlanLimit? picked;

  const PlanLengthChoice(this.allowed, {this.picked});

  PlanLengthChoice pick(PlanLimit length) => PlanLengthChoice(allowed, picked: length);

  /// For a program of [weeks]; null when the length is not the coach's to pick.
  PlanLimit? forWeeks(int weeks) {
    if (allowed.isEmpty) return null;
    if (picked != null) return picked;
    if (weeks > 1 && allowed.contains(PlanLimit.fourWeekPlan)) return PlanLimit.fourWeekPlan;
    return allowed.contains(PlanLimit.weekPlan) ? PlanLimit.weekPlan : allowed.first;
  }

  PlanLimit? get forBlank => forWeeks(1);

  /// The part of a program of [weeks] the client gets, when it is not all of it.
  PlanLimit? cutTo(int weeks) => switch (forWeeks(weeks)) {
        final length? when length.maxWeeks < weeks || length == PlanLimit.threeDayPlan => length,
        _ => null,
      };
}

/// The lengths to pick from, with what happens when none is.
class PlanLengthPicker extends StatelessWidget {
  final PlanLengthChoice choice;
  final TrainerPlanStrings strings;
  final ValueChanged<PlanLimit> onPick;

  const PlanLengthPicker({super.key, required this.choice, required this.strings, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 12),
      Text(strings.planLengthLabel, style: theme.labelLarge),
      Wrap(spacing: 8, children: [
        for (final length in choice.allowed)
          ChoiceChip(
            key: ValueKey('plan-length-${length.apiLength}'),
            label: Text(strings.lengthName(length)),
            selected: choice.picked == length,
            onSelected: (_) => onPick(length),
          ),
      ]),
      if (choice.picked == null && choice.allowed.contains(PlanLimit.fourWeekPlan))
        Text(strings.lengthNotPicked, key: const ValueKey('plan-length-hint'), style: theme.bodySmall),
    ]);
  }
}
