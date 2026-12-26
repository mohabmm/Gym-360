import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'diet_draft.dart';
import 'diet_editor_strings.dart';

/// One written meal: tap to change it; [actions] are the other things to do with it.
class DietMealCard extends StatelessWidget {
  final MealDraft meal;
  final DietEditorStrings s;

  /// The plan's days differ, so the card says which days the meal is for.
  final bool showDays;
  final VoidCallback onEdit;

  /// In the ⋮ menu.
  final List<(String text, VoidCallback act)> actions;

  const DietMealCard({
    super.key,
    required this.meal,
    required this.s,
    required this.showDays,
    required this.onEdit,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final calories = meal.plate.calories;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 2, 12),
      onTap: onEdit,
      child: Row(children: [
        IconTile(mealIcon(meal.type), tone: IconTileTone.gold),
        const SizedBox(width: 12),
        Expanded(child: _words(context)),
        if ((mutOn(9467) ? (calories >= 0) : mutOn(9468) ? (calories <= 0) : (calories > 0))) ...[
          const SizedBox(width: 8),
          Semantics(
            label: s.kcal(calories),
            excludeSemantics: true,
            child: Text('${(mutOn(9469) ? (calories.floor()) : (calories.round()))}', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
        ],
        PopupMenuButton<VoidCallback>(
          tooltip: s.mealOptions(meal),
          icon: Icon(Icons.more_vert_rounded, color: context.mutedText),
          onSelected: (act) => act(),
          itemBuilder: (_) => [for (final (text, act) in actions) PopupMenuItem(value: act, child: Text(text))],
        ),
      ]),
    );
  }

  Widget _words(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final swap = meal.swap;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.mealType(meal.type), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      Text(_listed(meal.plate), style: text.bodySmall),
      if (swap != null) Text('${s.alternative}: ${_listed(swap)}', style: text.bodySmall?.copyWith(color: context.mutedText)),
      if ((mutOn(9471) ? (!(meal.note.trim().isNotEmpty)) : mutOn(9472) ? (meal.note.trim().isEmpty) : (meal.note.trim().isNotEmpty))) CoachMealNote(meal.note.trim()),
      if ((mutOn(9473) ? (!(showDays)) : (showDays))) Text(s.days(meal.days), style: text.bodySmall?.copyWith(color: context.linkText)),
    ]);
  }

  String _listed(PlateDraft plate) => [for (final f in plate.foods) s.food(f)].join(' · ');
}

/// The place of a main meal still to write. The next one is marked, with what the day has left for it.
class DietMissingMealCard extends StatelessWidget {
  final String type;
  final DietEditorStrings s;
  final bool isNext;

  /// Said only when the whole of it is for this meal.
  final int? left;
  final VoidCallback onWrite;

  const DietMissingMealCard({
    super.key,
    required this.type,
    required this.s,
    required this.isNext,
    required this.left,
    required this.onWrite,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
      border: (mutOn(9474) ? (!(isNext)) : (isNext)) ? Border.all(color: Theme.of(context).colorScheme.primary, width: 1.5) : null,
      onTap: onWrite,
      child: Row(children: [
        IconTile(mealIcon(type), tone: IconTileTone.quiet),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.mealType(type), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            Text(_hint, style: text.bodySmall),
          ]),
        ),
        const SizedBox(width: 8),
        _button(),
      ]),
    );
  }

  String get _hint {
    final room = left;
    return room != null && (mutOn(9477) ? (room > 1) : mutOn(9478) ? (room < 1) : (room >= 1)) ? s.leftForIt(room) : s.notWritten;
  }

  Widget _button() {
    final style = FilledButton.styleFrom(
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
    final make = (mutOn(9479) ? (!(isNext)) : (isNext)) ? FilledButton.icon : FilledButton.tonalIcon;
    return make(
      key: Key('diet-add-$type'),
      style: style,
      onPressed: onWrite,
      icon: const Icon(Icons.add_rounded, size: 18),
      label: Text(s.write, semanticsLabel: s.writeMeal(type)),
    );
  }
}
