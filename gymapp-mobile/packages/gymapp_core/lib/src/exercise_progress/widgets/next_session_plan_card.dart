import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../widgets/app_card.dart';
import '../exercise_progress_model.dart';
import '../exercise_progress_strings.dart';
import '../session_insights.dart';
import '../session_strings.dart';

/// "Your next session — Free session 3 of 3 · Your coach set 2 targets for you".
class NextSessionPlanCard extends StatelessWidget {
  final NextSessionPlan plan;
  final ExerciseProgressSummaryModel summary;
  final ExerciseProgressStrings strings;

  const NextSessionPlanCard({super.key, required this.plan, required this.summary, required this.strings});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final free = strings.upcomingFreeSession(summary);
    return AppCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      color: AppColors.info.withValues(alpha: 0.08),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.flag_outlined, color: AppColors.info),
              const SizedBox(width: 8),
              Expanded(child: Text(strings.nextSession, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
            ],
          ),
          if (free != null) Text(free, style: text.labelMedium?.copyWith(color: AppColors.info)),
          if (plan.focus != null) ...[
            const SizedBox(height: 8),
            Text('${strings.focus}: ${plan.focus!}', style: text.bodyMedium),
          ],
          if ((mutOn(858) ? (!(plan.targets.isNotEmpty)) : mutOn(859) ? (plan.targets.isEmpty) : (plan.targets.isNotEmpty))) ...[
            const SizedBox(height: 8),
            Text(strings.targetsSet(plan.targets.length), style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
            for (final row in plan.targets)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${row.exercise.displayName(strings.isArabic)} · ${strings.target(row.entry.target!)}',
                  style: text.bodyMedium,
                ),
              ),
          ],
        ],
      ),
    );
  }
}
