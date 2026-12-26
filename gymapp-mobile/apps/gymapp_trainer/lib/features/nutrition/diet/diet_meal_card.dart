import 'package:flutter/material.dart';

import 'diet_draft.dart';
import 'trainer_diet_strings.dart';

/// One written meal: tap to change it; [actions] are the other things to do with it.
class DietMealCard extends StatelessWidget {
  final MealDraft meal;
  final TrainerDietStrings s;

  /// The plan's days differ, so the card says which days the meal is for.
  final bool showDays;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  /// In the ⋮ menu; with none the card has only a bin that removes the meal.
  final List<(String text, VoidCallback act)> actions;

  const DietMealCard({
    super.key,
    required this.meal,
    required this.s,
    required this.showDays,
    required this.onEdit,
    required this.onRemove,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final calories = meal.plate.calories;
    final swap = meal.swap;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 4, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text([s.mealType(meal.type), if (calories > 0) s.kcal(calories)].join(' · '),
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              ),
              _menu(),
            ]),
            Text([for (final f in meal.plate.foods) s.food(f)].join(' · ')),
            if (swap != null)
              Text('${s.alternative}: ${[for (final f in swap.foods) s.food(f)].join(' · ')}', style: theme.textTheme.bodySmall),
            if (meal.note.trim().isNotEmpty) Text(meal.note.trim(), style: theme.textTheme.bodySmall),
            if (showDays) Text(s.days(meal.days), style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary)),
          ]),
        ),
      ),
    );
  }

  Widget _menu() => actions.isEmpty
      ? IconButton(icon: const Icon(Icons.delete_outline), tooltip: s.removeMeal, onPressed: onRemove)
      : PopupMenuButton<VoidCallback>(
          onSelected: (act) => act(),
          itemBuilder: (_) => [for (final (text, act) in actions) PopupMenuItem(value: act, child: Text(text))],
        );
}
