import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/friendly_error.dart';
import '../../../../core/last_data.dart';
import '../../../../core/router.dart';
import '../../../plan/presentation/trainee_plan_strings.dart';
import '../providers/workouts_providers.dart';

class ExerciseLibraryScreen extends ConsumerWidget {
  const ExerciseLibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(7460) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final logsAsync = ref.watch(workoutLogsProvider);
    final assignmentsAsync = ref.watch(workoutAssignmentsProvider);
    final exercisesAsync = ref.watch(exerciseLibraryProvider);
    final searchQuery = ref.watch(exerciseSearchQueryProvider);
    // Coach-logged sessions live in "My training"; the self-log history is the fallback.
    final historyRoute = (mutOn(7461) ? (!(ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptExerciseProgress))) : (ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptExerciseProgress)))
        ? AppRoutes.exerciseProgress
        : AppRoutes.workoutHistory;

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(7462) ? (!(isArabic)) : (isArabic)) ? 'التمارين' : 'Workouts'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: (mutOn(7463) ? (!(isArabic)) : (isArabic)) ? 'السجل' : 'History',
            onPressed: () => context.push(historyRoute),
          ),
        ],
      ),
      body: TabletBody(child: RefreshIndicator(
        onRefresh: () async {
          if (!mutOn(7464)) { ref.invalidate(workoutLogsProvider); }
          if (!mutOn(7465)) { ref.invalidate(workoutAssignmentsProvider); }
          if (!mutOn(7466)) { ref.invalidate(exerciseLibraryProvider); }
        },
        child: CustomScrollView(
          slivers: [
            // Search bar
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: _SearchBar(isArabic: isArabic),
              ),
            ),

            // When searching, show exercise library results instead of workouts
            if ((mutOn(7467) ? (!(searchQuery.isNotEmpty)) : mutOn(7468) ? (searchQuery.isEmpty) : (searchQuery.isNotEmpty))) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Text(
                    (mutOn(7469) ? (!(isArabic)) : (isArabic)) ? 'نتائج البحث' : 'Search Results',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              exercisesAsync.when(
                data: (exercises) {
                  if ((mutOn(7470) ? (!(exercises.isEmpty)) : mutOn(7471) ? (exercises.isNotEmpty) : (exercises.isEmpty))) {
                    return SliverToBoxAdapter(
                      child: EmptyState(
                        icon: Icons.search_off,
                        title: (mutOn(7472) ? (!(isArabic)) : (isArabic)) ? 'لا توجد نتائج' : 'No results',
                        subtitle: (mutOn(7473) ? (!(isArabic)) : (isArabic))
                            ? 'جرب كلمة بحث أخرى'
                            : 'Try a different search term',
                      ),
                    );
                  }
                  return SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _ExerciseTile(
                        exercise: exercises[index],
                        isArabic: isArabic,
                      ),
                      childCount: exercises.length,
                    ),
                  );
                },
                loading: () => const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
                error: (error, _) => SliverToBoxAdapter(
                  child: AppErrorWidget(
                    message: friendlyError(error, isArabic: isArabic),
                    onRetry: () => ref.invalidate(exerciseLibraryProvider),
                  ),
                ),
              ),
            ] else ...[
              // Assigned workouts section
              SliverToBoxAdapter(
                child: assignmentsAsync.when(
                  skipError: ref.watch(keepLastDataProvider),
                  data: (assignments) {
                    if ((mutOn(7474) ? (!(assignments.isEmpty)) : mutOn(7475) ? (assignments.isNotEmpty) : (assignments.isEmpty))) return const SizedBox.shrink();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 4),
                          child: Text(
                            (mutOn(7476) ? (!(isArabic)) : (isArabic)) ? 'تمارين مخصصة لك' : 'Assigned Workouts',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        ...assignments.map(
                          (a) => _WorkoutAssignmentTile(
                            assignment: a,
                            isArabic: isArabic,
                          ),
                        ),
                        const Divider(height: 24),
                      ],
                    );
                  },
                  loading: () => const SizedBox.shrink(),
                  error: (error, _) => AppErrorWidget(
                    compact: true,
                    message: friendlyError(error, isArabic: isArabic),
                    onRetry: () => ref.invalidate(workoutAssignmentsProvider),
                  ),
                ),
              ),

              // Recent Workouts (logged sessions)
              SliverToBoxAdapter(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        (mutOn(7477) ? (!(isArabic)) : (isArabic)) ? 'تماريني الأخيرة' : 'Recent Workouts',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),

              logsAsync.when(
                skipError: ref.watch(keepLastDataProvider),
                data: (logs) {
                  if ((mutOn(7478) ? (!(logs.isEmpty)) : mutOn(7479) ? (logs.isNotEmpty) : (logs.isEmpty))) {
                    return SliverToBoxAdapter(
                      child: EmptyState(
                        icon: Icons.fitness_center_outlined,
                        title: TraineePlanStrings(isArabic).noSessionsYet,
                        subtitle: TraineePlanStrings(isArabic).resultsShowHere,
                      ),
                    );
                  }
                  final recent = (mutOn(7480) ? (logs.skip(5)) : (logs.take(5))).toList();
                  return SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        if ((mutOn(7481) ? (index != recent.length) : (index == recent.length))) {
                          if ((mutOn(7482) ? (logs.length < recent.length) : mutOn(7483) ? (logs.length > recent.length) : (logs.length <= recent.length))) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 4),
                            child: TextButton(
                              onPressed: () =>
                                  context.push(historyRoute),
                              child: Text(
                                (mutOn(7484) ? (!(isArabic)) : (isArabic)) ? 'عرض الكل' : 'View all',
                              ),
                            ),
                          );
                        }
                        return _WorkoutLogTile(
                          log: recent[index],
                          isArabic: isArabic,
                        );
                      },
                      childCount: recent.length + 1,
                    ),
                  );
                },
                loading: () => const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
                error: (error, _) => SliverToBoxAdapter(
                  child: AppErrorWidget(
                    message: friendlyError(error, isArabic: isArabic),
                    onRetry: () => ref.invalidate(workoutLogsProvider),
                  ),
                ),
              ),

              // Exercise Library section
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Text(
                    (mutOn(7485) ? (!(isArabic)) : (isArabic)) ? 'مكتبة التمارين' : 'Exercise Library',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),

              exercisesAsync.when(
                data: (exercises) {
                  if ((mutOn(7486) ? (!(exercises.isEmpty)) : mutOn(7487) ? (exercises.isNotEmpty) : (exercises.isEmpty))) {
                    return SliverToBoxAdapter(
                      child: EmptyState(
                        icon: Icons.fitness_center_outlined,
                        title: (mutOn(7488) ? (!(isArabic)) : (isArabic)) ? 'لا توجد تمارين' : 'No exercises',
                        subtitle: (mutOn(7489) ? (!(isArabic)) : (isArabic))
                            ? 'ابحث عن تمرين بالأعلى'
                            : 'Search for an exercise above',
                      ),
                    );
                  }
                  return SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _ExerciseTile(
                        exercise: exercises[index],
                        isArabic: isArabic,
                      ),
                      childCount: exercises.length,
                    ),
                  );
                },
                loading: () => const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
                error: (error, _) => SliverToBoxAdapter(
                  child: AppErrorWidget(
                    message: friendlyError(error, isArabic: isArabic),
                    onRetry: () => ref.invalidate(exerciseLibraryProvider),
                  ),
                ),
              ),
            ],

            const SliverToBoxAdapter(child: SizedBox(height: 80)),
          ],
        ),
      )),
    );
  }
}

class _SearchBar extends ConsumerWidget {
  final bool isArabic;
  const _SearchBar({required this.isArabic});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TextField(
      decoration: InputDecoration(
        hintText: (mutOn(7490) ? (!(isArabic)) : (isArabic)) ? 'ابحث عن تمرين...' : 'Search exercises...',
        prefixIcon: const Icon(Icons.search),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        filled: true,
      ),
      onChanged: (value) {
        if (!mutOn(7491)) { ref.read(exerciseSearchQueryProvider.notifier).state = value; }
      },
    );
  }
}

class _ExerciseTile extends StatelessWidget {
  final ExerciseModel exercise;
  final bool isArabic;

  const _ExerciseTile({required this.exercise, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final name = (mutOn(7492) ? (isArabic || exercise.nameAr != null) : (isArabic && exercise.nameAr != null)) ? exercise.nameAr! : exercise.name;
    final muscles = (mutOn(7494) ? (!(exercise.muscleGroups.isEmpty)) : mutOn(7495) ? (exercise.muscleGroups.isNotEmpty) : (exercise.muscleGroups.isEmpty))
        ? null
        : ExerciseLabels.muscleGroups(exercise.muscleGroups, language: AppLanguage.of(context));
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: ExerciseMediaView(url: exercise.demoMediaUrl, size: 48),
      title: Text(name),
      subtitle: muscles == null ? null : Text(muscles),
      onTap: () => showExerciseMediaSheet(
        context,
        ExerciseMediaDetails(title: name, subtitle: muscles, mediaUrl: exercise.demoMediaUrl),
        isArabic: isArabic,
      ),
    );
  }
}

class _WorkoutLogTile extends StatelessWidget {
  final WorkoutLogModel log;
  final bool isArabic;

  const _WorkoutLogTile({required this.log, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat((mutOn(7497) ? (!(isArabic)) : (isArabic)) ? 'dd/MM/yyyy' : 'MMM dd, yyyy')
        .format(log.date ?? log.startedAt.toLocal());
    final title =
        log.workoutName ?? TraineePlanStrings(isArabic).sessionWithCoach;

    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            Icons.fitness_center,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        title:
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(dateStr),
            if (log.durationMinutes != null)
              Text(
                '${log.durationMinutes} ${(mutOn(7499) ? (!(isArabic)) : (isArabic)) ? 'دقيقة' : 'min'} • ${TraineePlanStrings(isArabic).setCount(log.sets.length)}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w500,
                ),
              )
            else
              Text(
                TraineePlanStrings(isArabic).setCount(log.sets.length),
              ),
          ],
        ),
      ),
    );
  }
}

class _WorkoutAssignmentTile extends StatelessWidget {
  final WorkoutAssignmentModel assignment;
  final bool isArabic;

  const _WorkoutAssignmentTile(
      {required this.assignment, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final workout = assignment.workout;
    final workoutId = workout?.id ?? assignment.workoutId;
    if (workoutId == null) return const SizedBox.shrink();

    return AppCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.orange.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.assignment, color: Colors.orange),
        ),
        title: Text(
          workout?.name ?? ((mutOn(7501) ? (!(isArabic)) : (isArabic)) ? 'تمرين مخصص' : 'Assigned Workout'),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text((mutOn(7502) ? (!(isArabic)) : (isArabic)) ? 'من المدرب' : 'From trainer'),
        trailing: FilledButton.tonal(
          onPressed: () => context
              .push('${AppRoutes.workoutPreview}?workoutId=$workoutId'),
          child: Text((mutOn(7503) ? (!(isArabic)) : (isArabic)) ? 'عرض' : 'View'),
        ),
      ),
    );
  }
}
