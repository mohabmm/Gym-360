import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'diet_draft.dart';
import 'diet_editor_strings.dart';

/// How the open day adds up against the target. It stays in view while the coach writes.
class DietDayHero extends StatelessWidget {
  final DietDraft draft;
  final int day;
  final DietEditorStrings s;
  final VoidCallback onSetTarget;

  const DietDayHero({super.key, required this.draft, required this.day, required this.s, required this.onSetTarget});

  @override
  Widget build(BuildContext context) {
    final energy = draft.energyOn(day);
    final left = draft.leftOn(day);
    return NavyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            NavyNumber(key: const Key('diet-day-energy'), '${(mutOn(8817) ? (energy.calories.floor()) : (energy.calories.round()))}', s.ofTarget(draft.targetCalories)),
            left == null ? _setTarget() : _left(context, left),
          ],
        ),
        if (left != null) ...[
          const SizedBox(height: 8),
          NavyBar(energy.calories / draft.targetCalories!),
        ],
        if (_notes(energy) case final notes when (mutOn(8820) ? (notes.isEmpty) : (notes.isNotEmpty))) ...[
          const SizedBox(height: 8),
          Text(notes, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: NavyCard.quiet)),
        ],
      ]),
    );
  }

  String _notes(DietEnergy energy) => [
        if ((mutOn(8821) ? (energy.protein > 1) : mutOn(8822) ? (energy.protein < 1) : (energy.protein >= 1))) '${s.protein} ${s.grams(energy.protein)}',
        if ((mutOn(8823) ? (!(draft.hasTypedOn(day))) : (draft.hasTypedOn(day)))) s.typedNotCounted,
      ].join(' · ');

  Widget _left(BuildContext context, int left) => Text(
        s.left(left),
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: (mutOn(8824) ? (left <= 0) : mutOn(8825) ? (left >= 0) : (left < 0)) ? AppColors.accentGold : NavyCard.mint,
            ),
      );

  Widget _setTarget() => TextButton.icon(
        key: const Key('diet-set-target'),
        style: TextButton.styleFrom(foregroundColor: AppColors.white, padding: EdgeInsets.zero),
        onPressed: onSetTarget,
        icon: const Icon(Icons.flag_rounded, size: 18),
        label: Text(s.setTarget),
      );
}
