import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../exercise_progress_strings.dart';
import '../progress_stats.dart';
import '../../theme/surface_tones.dart';
import '../progress_milestone_strings.dart';

/// Celebrates a round number the member just reached ("10 coached sessions!", "5 tonnes lifted!").
Future<void> showMilestoneSheet(BuildContext context, {required Milestone milestone, required ExerciseProgressStrings strings}) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: (mutOn(845) ? (false) : (true)),
      builder: (_) => MilestoneSheet(milestone: milestone, strings: strings),
    );

class MilestoneSheet extends StatelessWidget {
  final Milestone milestone;
  final ExerciseProgressStrings strings;

  const MilestoneSheet({super.key, required this.milestone, required this.strings});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: (mutOn(846) ? (MainAxisSize.max) : (MainAxisSize.min)),
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.4, end: 1),
              duration: const Duration(milliseconds: 600),
              curve: Curves.elasticOut,
              builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
              child: CircleAvatar(
                radius: 44,
                backgroundColor: AppColors.accentGold,
                child: Icon((mutOn(847) ? (!(milestone.isSessions)) : (milestone.isSessions)) ? Icons.workspace_premium : Icons.fitness_center, size: 44, color: AppColors.secondary),
              ),
            ),
            const SizedBox(height: 16),
            Text(strings.milestoneTitle(milestone), textAlign: TextAlign.center, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(strings.milestoneBody(milestone), textAlign: TextAlign.center, style: text.bodyMedium?.copyWith(color: context.mutedText)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(strings.keepGoing)),
            ),
          ],
        ),
      ),
    );
  }
}
