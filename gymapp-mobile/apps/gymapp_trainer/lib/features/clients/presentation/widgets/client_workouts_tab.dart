import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../workouts/presentation/providers/workout_providers.dart';
import '../../../workouts/presentation/workout_names.dart';

/// The workouts this coach gave the client, each with its name and the day it starts. The server
/// only says which workout it is, so the names come from the coach's own list.
class ClientWorkoutsTab extends ConsumerWidget {
  final List<WorkoutAssignmentModel> assignments;
  final bool isArabic;

  const ClientWorkoutsTab({super.key, required this.assignments, required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if ((mutOn(8355) ? (!(assignments.isEmpty)) : mutOn(8356) ? (assignments.isNotEmpty) : (assignments.isEmpty))) {
      return EmptyState(
        icon: Icons.fitness_center,
        title: (mutOn(8357) ? (!(isArabic)) : (isArabic)) ? 'لا توجد تمارين معينة' : 'No workouts assigned',
      );
    }
    final workouts = {for (final w in ref.watch(trainerWorkoutsProvider).valueOrNull ?? const <WorkoutModel>[]) w.id: w};
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [for (final a in assignments) _tile(a, workouts[a.workoutId])],
    );
  }

  Widget _tile(WorkoutAssignmentModel assignment, WorkoutModel? workout) {
    final from = assignment.startDate;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.fitness_center)),
        title: Text(workout?.shownName(isArabic: isArabic) ?? ((mutOn(8358) ? (!(isArabic)) : (isArabic)) ? 'تمرين' : 'Workout')),
        subtitle: from == null ? null : Text(DateFormat('dd/MM/yyyy').format(from)),
      ),
    );
  }
}
