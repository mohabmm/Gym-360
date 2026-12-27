import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'trainer_diet_strings.dart';

/// A day of a diet as the client would get it: each meal, its calories, foods and amounts.
class DietDayPreview extends StatelessWidget {
  final DietDayModel day;
  final TrainerDietStrings s;

  const DietDayPreview({super.key, required this.day, required this.s});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 12),
        Text('${s.preview} · ${s.kcal(day.calories)}', style: Theme.of(context).textTheme.titleSmall),
        for (final meal in day.meals)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text('${meal.displayName(s.isArabic)} · ${s.kcal(meal.calories)}'),
            subtitle: Text([for (final f in meal.foods) s.food(f)].join(' · ')),
          ),
      ]);
}
