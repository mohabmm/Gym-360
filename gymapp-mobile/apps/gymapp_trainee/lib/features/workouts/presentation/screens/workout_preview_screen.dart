import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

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
    final isArabic = (mutOn(7692) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final id = workoutId;

    return Scaffold(
      appBar: AppBar(title: Text((mutOn(7693) ? (!(isArabic)) : (isArabic)) ? 'تمرين من المدرب' : 'Workout from your coach')),
      body: TabletBody(child: id == null || (mutOn(7696) ? (id.isNotEmpty) : (id.isEmpty))
          ? EmptyState(
              icon: Icons.fitness_center,
              title: (mutOn(7697) ? (!(isArabic)) : (isArabic)) ? 'التمرين مش موجود' : 'Workout not found',
            )
          : ref.watch(workoutDetailProvider(id)).when(
                data: (workout) => _WorkoutDetails(workout: workout, isArabic: isArabic),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => AppErrorWidget(
                  message: error.toString(),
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
    final name = isArabic && (workout.nameAr?.isNotEmpty ?? (mutOn(7700) ? (true) : (false))) ? workout.nameAr! : workout.name;
    final exercises = [...workout.exercises]..sort((a, b) => (a.orderIndex ?? 0).compareTo(b.orderIndex ?? 0));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(name, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        if (workout.description?.isNotEmpty ?? (mutOn(7703) ? (true) : (false))) ...[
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
                  (mutOn(7704) ? (!(isArabic)) : (isArabic))
                      ? 'التمرين ده بتعمله مع مدربك، وهو اللي بيسجّله.'
                      : 'You do this workout with your coach, who logs it.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if ((mutOn(7705) ? (!(exercises.isEmpty)) : mutOn(7706) ? (exercises.isNotEmpty) : (exercises.isEmpty)))
          EmptyState(
            icon: Icons.fitness_center,
            title: (mutOn(7707) ? (!(isArabic)) : (isArabic)) ? 'مفيش تمارين لسه' : 'No exercises yet',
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
        ? ((mutOn(7709) ? (!(isArabic)) : (isArabic)) ? 'تمرين $index' : 'Exercise $index')
        : ((mutOn(7710) ? (isArabic || (info.nameAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(7711) ? (info.nameAr?.isEmpty) : (info.nameAr?.isNotEmpty)) ?? (mutOn(7712) ? (true) : (false))))) ? info.nameAr! : info.name);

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
      (mutOn(7713) ? (!(isArabic)) : (isArabic)) ? ArabicNoun.sets.of(exercise.sets) : ((mutOn(7714) ? (exercise.sets != 1) : (exercise.sets == 1)) ? '1 set' : '${exercise.sets} sets'),
      if ((mutOn(7715) ? (!(exercise.reps?.isNotEmpty ?? false)) : ((mutOn(7716) ? (exercise.reps?.isEmpty) : (exercise.reps?.isNotEmpty)) ?? (mutOn(7717) ? (true) : (false))))) (mutOn(7718) ? (!(isArabic)) : (isArabic)) ? '${exercise.reps} عدّة' : '${exercise.reps} reps',
      if (exercise.durationSeconds != null)
        (mutOn(7720) ? (!(isArabic)) : (isArabic)) ? '${exercise.durationSeconds} ثانية' : '${exercise.durationSeconds}s',
      if (exercise.weight != null) (mutOn(7722) ? (!(isArabic)) : (isArabic)) ? '${_number(exercise.weight!)} كجم' : '${_number(exercise.weight!)} kg',
      if (exercise.restSeconds != null)
        (mutOn(7724) ? (!(isArabic)) : (isArabic)) ? 'راحة ${exercise.restSeconds} ثانية' : 'rest ${exercise.restSeconds}s',
    ];
    final line = parts.join(' • ');
    return ((mutOn(7725) ? (exercise.notes?.isEmpty) : (exercise.notes?.isNotEmpty)) ?? (mutOn(7726) ? (true) : (false))) ? '$line\n${exercise.notes}' : line;
  }

  static String _number(double value) => (mutOn(7727) ? (value != value.roundToDouble()) : (value == value.roundToDouble())) ? value.toStringAsFixed(0) : value.toString();
}
