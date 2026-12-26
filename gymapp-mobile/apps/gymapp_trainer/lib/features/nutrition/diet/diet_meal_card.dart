import 'package:flutter/material.dart';

import 'diet_draft.dart';
import 'trainer_diet_strings.dart';

/// One written meal: tap to change it. A meal shared by several days can also be changed or
/// removed on the open [day] only.
class DietMealCard extends StatelessWidget {
  final MealDraft meal;
  final TrainerDietStrings s;

  /// The open day when the plan's days differ; null when every meal is for every day.
  final int? day;
  final VoidCallback onEdit;
  final VoidCallback onEditDay;
  final VoidCallback onRemove;
  final VoidCallback onRemoveDay;

  const DietMealCard({
    super.key,
    required this.meal,
    required this.s,
    required this.day,
    required this.onEdit,
    required this.onEditDay,
    required this.onRemove,
    required this.onRemoveDay,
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
            if (day != null) Text(s.days(meal.days), style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary)),
          ]),
        ),
      ),
    );
  }

  Widget _menu() {
    final open = day;
    if (open == null || meal.days.length == 1) {
      return IconButton(icon: const Icon(Icons.delete_outline), tooltip: s.removeMeal, onPressed: onRemove);
    }
    return PopupMenuButton<VoidCallback>(
      onSelected: (act) => act(),
      itemBuilder: (_) => [
        PopupMenuItem(value: onEditDay, child: Text(s.editOn(open))),
        PopupMenuItem(value: onRemoveDay, child: Text(s.removeOn(open))),
        PopupMenuItem(value: onRemove, child: Text(s.removeAllDays)),
      ],
    );
  }
}
