import 'package:gymapp_core/gymapp_core.dart';

/// About how long a plan day takes: each set's work (≈40 s, or its time) plus its rest.
int estimatedPlanDayMinutes(PlanDayModel day) {
  final seconds = day.exercises.fold<int>(0, (sum, e) => sum + e.sets * ((e.seconds ?? 40) + (e.restSeconds ?? 60)));
  return (seconds / 60).ceil();
}
