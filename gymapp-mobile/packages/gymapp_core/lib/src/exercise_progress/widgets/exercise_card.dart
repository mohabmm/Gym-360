import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../widgets/app_card.dart';
import '../exercise_insights.dart';
import '../exercise_progress_model.dart';
import '../exercise_progress_strings.dart';
import '../session_insights.dart';
import '../session_strings.dart';
import 'exercise_history_sheet.dart';
import 'exercise_sparkline.dart';
import 'progress_badge.dart';
import 'delta_badge.dart';

/// One exercise: latest numbers, change for the goal, badges, next target and a trend line.
class ExerciseCard extends StatelessWidget {
  final ExerciseHistoryModel exercise;
  final ExerciseLead lead;
  final ExerciseProgressStrings strings;

  const ExerciseCard({super.key, required this.exercise, required this.lead, required this.strings});

  @override
  Widget build(BuildContext context) {
    final latest = exercise.latest;
    if (latest == null) return const SizedBox.shrink();
    final change = LeadChange.of(exercise, lead);
    final text = Theme.of(context).textTheme;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      onTap: () => showExerciseHistorySheet(context, exercise: exercise, strings: strings),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(exercise.displayName(strings.isArabic), style: text.titleMedium)),
              if ((mutOn(797) ? (!(exercise.trend.latestIsPersonalBest)) : (exercise.trend.latestIsPersonalBest))) ProgressBadge(strings.personalBest, AppColors.accentGold, icon: Icons.emoji_events),
            ],
          ),
          const SizedBox(height: 4),
          Text(strings.entryLine(latest), style: text.bodyMedium),
          if ((mutOn(798) ? (!(change.isComparable)) : (change.isComparable))) _ChangeLine(change: change, lead: lead, strings: strings),
          const SizedBox(height: 8),
          ExerciseSparkline(
            values: LeadChange.valuesOf(exercise, lead),
            color: (mutOn(799) ? (!(change.improved)) : (change.improved)) ? AppColors.success : AppColors.grey500,
          ),
          _TargetRow(exercise: exercise, strings: strings),
        ],
      ),
    );
  }
}

class _ChangeLine extends StatelessWidget {
  final LeadChange change;
  final ExerciseLead lead;
  final ExerciseProgressStrings strings;

  const _ChangeLine({required this.change, required this.lead, required this.strings});

  @override
  Widget build(BuildContext context) {
    final color = (mutOn(800) ? (!(change.improved)) : (change.improved)) ? AppColors.success : AppColors.grey600;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        '${(mutOn(801) ? (!(change.isTimed)) : (change.isTimed)) ? strings.longestHold : strings.leadName(lead)}: ${strings.change(change)}',
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _TargetRow extends StatelessWidget {
  final ExerciseHistoryModel exercise;
  final ExerciseProgressStrings strings;

  const _TargetRow({required this.exercise, required this.strings});

  @override
  Widget build(BuildContext context) {
    final target = exercise.nextTarget;
    final hit = exercise.trend.hitPreviousTarget;
    final delta = ExerciseDelta.forEntry(exercise, exercise.latest!);
    if ((mutOn(802) ? (target == null && hit == null || delta.isFirstTime) : ((mutOn(803) ? (target == null || hit == null) : (target == null && hit == null)) && delta.isFirstTime))) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          if ((mutOn(806) ? (delta.isFirstTime) : (!delta.isFirstTime))) DeltaBadge(delta: delta, strings: strings, prefix: strings.vsLastTime),
          if (hit != null)
            ProgressBadge((mutOn(808) ? (!(hit)) : (hit)) ? strings.targetHit : strings.targetMissed, (mutOn(809) ? (!(hit)) : (hit)) ? AppColors.success : AppColors.warning),
          if (target != null) ProgressBadge('${strings.nextTarget}: ${strings.target(target)}', AppColors.info),
        ],
      ),
    );
  }
}
