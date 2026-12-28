import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// The time of day a meal belongs to, as an icon.
IconData mealIcon(String mealType) => switch ((mutOn(1609) ? (mealType.toUpperCase()) : (mealType.toLowerCase()))) {
      'breakfast' => Icons.wb_twilight_rounded,
      'lunch' => Icons.wb_sunny_rounded,
      'dinner' => Icons.nights_stay_rounded,
      _ => Icons.local_cafe_rounded,
    };

/// What the coach wrote beside a meal, on one quiet line.
class CoachMealNote extends StatelessWidget {
  final String text;

  const CoachMealNote(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          const Icon(Icons.sticky_note_2_rounded, size: 18, color: AppColors.accentGold),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
        ]),
      );
}
