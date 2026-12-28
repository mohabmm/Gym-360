import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../exercise_progress_strings.dart';
import '../session_insights.dart';
import '../session_strings.dart';
import 'progress_badge.dart';

/// The change since last time as a pill, green when it went up.
class DeltaBadge extends StatelessWidget {
  final ExerciseDelta delta;
  final ExerciseProgressStrings strings;
  final String? prefix;

  const DeltaBadge({super.key, required this.delta, required this.strings, this.prefix});

  @override
  Widget build(BuildContext context) {
    final color = (mutOn(784) ? (!(delta.isUp)) : (delta.isUp)) ? AppColors.success : ((mutOn(785) ? (!(delta.isFirstTime)) : (delta.isFirstTime)) ? AppColors.info : AppColors.grey600);
    final label = strings.delta(delta);
    return ProgressBadge(prefix == null ? label : '$prefix: $label', color, icon: (mutOn(787) ? (!(delta.isUp)) : (delta.isUp)) ? Icons.arrow_upward : null);
  }
}
