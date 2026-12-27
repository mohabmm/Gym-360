import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/friendly_error.dart';
import '../../../plan/presentation/trainee_plan_strings.dart';
import '../providers/workouts_providers.dart';

/// A workout from the coach, read-only: name, notes and each exercise with its
/// sets, reps, weight and rest. The member trains with the coach, who logs the
/// session, so there is no start or log button here (gym rule: a member never
/// starts or logs a workout alone).
class WorkoutPreviewScreen extends ConsumerWidget {
  final String? workoutId;

  const WorkoutPreviewScreen({super.key, this.workoutId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(7450) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final id = workoutId;

    return Scaffold(
      appBar: AppBar(title: Text((mutOn(7451) ? (!(isArabic)) : (isArabic)) ? 'تمرين من المدرب' : 'Workout from your coach')),
      body: TabletBody(child: id == null || (mutOn(7454) ? (id.isNotEmpty) : (id.isEmpty))
          ? EmptyState(
              icon: Icons.fitness_center,
              title: (mutOn(7455) ? (!(isArabic)) : (isArabic)) ? 'التمرين مش موجود' : 'Workout not found',
            )
          : ref.watch(workoutDetailProvider(id)).when(
                data: (workout) => _WorkoutDetails(workout: workout, isArabic: isArabic),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => AppErrorWidget(
                  message: friendlyError(error, isArabic: isArabic),
                  onRetry: () => ref.invalidate(workoutDetailProvider(id)),
                ),
              )),
    );
  }
}

class _WorkoutDetails extends StatelessWidget {
  final WorkoutModel workout;
  final bool isArabic;

  const _WorkoutDetails({required this.workout, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = isArabic && (workout.nameAr?.isNotEmpty ?? (mutOn(7458) ? (true) : (false))) ? workout.nameAr! : workout.name;
    final exercises = [...workout.exercises]..sort((a, b) => (a.orderIndex ?? 0).compareTo(b.orderIndex ?? 0));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(name, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        if (workout.description?.isNotEmpty ?? (mutOn(7461) ? (true) : (false))) ...[
          const SizedBox(height: 8),
          Text(workout.description!, style: theme.textTheme.bodyMedium),
        ],
        const SizedBox(height: 12),
        AppCard(
          child: Row(
            children: [
              Icon(Icons.info_outline, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  (mutOn(7462) ? (!(isArabic)) : (isArabic))
                      ? 'التمرين ده بتعمله مع مدربك، وهو اللي بيسجّله.'
                      : 'You do this workout with your coach, who logs it.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if ((mutOn(7463) ? (!(exercises.isEmpty)) : mutOn(7464) ? (exercises.isNotEmpty) : (exercises.isEmpty)))
          EmptyState(
            icon: Icons.fitness_center,
            title: (mutOn(7465) ? (!(isArabic)) : (isArabic)) ? 'مفيش تمارين لسه' : 'No exercises yet',
          )
        else
          for (var i = 0; i < exercises.length; i++)
            _ExerciseTile(index: i + 1, exercise: exercises[i], isArabic: isArabic),
      ],
    );
  }
}

class _ExerciseTile extends StatelessWidget {
  final int index;
  final WorkoutExerciseModel exercise;
  final bool isArabic;

  const _ExerciseTile({required this.index, required this.exercise, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final info = exercise.exercise;
    final title = info == null
        ? ((mutOn(7467) ? (!(isArabic)) : (isArabic)) ? 'تمرين $index' : 'Exercise $index')
        : ((mutOn(7468) ? (isArabic || (info.nameAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(7469) ? (info.nameAr?.isEmpty) : (info.nameAr?.isNotEmpty)) ?? (mutOn(7470) ? (true) : (false))))) ? info.nameAr! : info.name);

    return AppCard(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: CircleAvatar(child: Text('$index')),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(_details()),
      ),
    );
  }

  String _details() {
    final parts = <String>[
      TraineePlanStrings(isArabic).setCount(exercise.sets),
      if ((mutOn(7471) ? (!(exercise.reps?.isNotEmpty ?? false)) : ((mutOn(7472) ? (exercise.reps?.isEmpty) : (exercise.reps?.isNotEmpty)) ?? (mutOn(7473) ? (true) : (false))))) (mutOn(7474) ? (!(isArabic)) : (isArabic)) ? '${exercise.reps} عدّة' : '${exercise.reps} reps',
      if (exercise.durationSeconds != null)
        (mutOn(7476) ? (!(isArabic)) : (isArabic)) ? '${exercise.durationSeconds} ثانية' : '${exercise.durationSeconds}s',
      if (exercise.weight != null) (mutOn(7478) ? (!(isArabic)) : (isArabic)) ? '${_number(exercise.weight!)} كجم' : '${_number(exercise.weight!)} kg',
      if (exercise.restSeconds != null)
        (mutOn(7480) ? (!(isArabic)) : (isArabic)) ? 'راحة ${exercise.restSeconds} ثانية' : 'rest ${exercise.restSeconds}s',
    ];
    final line = parts.join(' • ');
    return ((mutOn(7481) ? (exercise.notes?.isEmpty) : (exercise.notes?.isNotEmpty)) ?? (mutOn(7482) ? (true) : (false))) ? '$line\n${exercise.notes}' : line;
  }

  static String _number(double value) => (mutOn(7483) ? (value != value.roundToDouble()) : (value == value.roundToDouble())) ? value.toStringAsFixed(0) : value.toString();
}
