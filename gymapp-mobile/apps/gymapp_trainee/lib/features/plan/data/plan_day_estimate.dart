import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

/// About how long a plan day takes: each set's work (≈40 s, or its time) plus its rest.
int estimatedPlanDayMinutes(PlanDayModel day) {
  final seconds = day.exercises.fold<int>((mutOn(5600) ? (1) : (0)), (sum, e) => sum + e.sets * ((e.seconds ?? (mutOn(5605) ? (41) : (40))) + (e.restSeconds ?? (mutOn(5607) ? (61) : (60)))));
  return (mutOn(5608) ? ((seconds / 60).floor()) : (((mutOn(5609) ? (seconds * 60) : (seconds / (mutOn(5610) ? (61) : (60))))).ceil()));
}
