import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/last_data.dart';
import '../../../../core/providers.dart';
import '../../data/datasources/workouts_remote_datasource.dart';
import '../../data/repositories/workouts_repository.dart';

final workoutsRemoteDataSourceProvider =
    Provider<WorkoutsRemoteDataSource>((ref) {
  return WorkoutsRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final workoutsRepositoryProvider = Provider<WorkoutsRepository>((ref) {
  return WorkoutsRepository(
    remoteDataSource: ref.watch(workoutsRemoteDataSourceProvider),
  );
});

/// All workouts (assigned + templates)
final workoutsProvider = FutureProvider.autoDispose<List<WorkoutModel>>((ref) async {
  ref.keepForMember();
  final repo = ref.watch(workoutsRepositoryProvider);
  return repo.getWorkouts();
});

/// Workout assignments from trainer
final workoutAssignmentsProvider =
    FutureProvider.autoDispose<List<WorkoutAssignmentModel>>((ref) async {
  ref.keepForMember();
  final repo = ref.watch(workoutsRepositoryProvider);
  return repo.getWorkoutAssignments();
});

/// Single workout detail
final workoutDetailProvider =
    FutureProvider.autoDispose.family<WorkoutModel, String>((ref, id) async {
  ref.keepForMember();
  final repo = ref.watch(workoutsRepositoryProvider);
  return repo.getWorkoutById(id);
});

/// Workout history/logs
final workoutLogsProvider =
    FutureProvider.autoDispose<List<WorkoutLogModel>>((ref) async {
  ref.keepForMember();
  final repo = ref.watch(workoutsRepositoryProvider);
  return repo.getWorkoutLogs();
});

/// Exercise library with optional filter
final exerciseSearchQueryProvider = StateProvider<String>((ref) => '');
final exerciseMuscleGroupFilterProvider = StateProvider<String?>((ref) => null);

final exerciseLibraryProvider =
    FutureProvider<List<ExerciseModel>>((ref) async {
  final query = ref.watch(exerciseSearchQueryProvider);
  final muscleGroup = ref.watch(exerciseMuscleGroupFilterProvider);
  final repo = ref.watch(workoutsRepositoryProvider);
  return repo.getExercises(
    query: query.isEmpty ? null : query,
    muscleGroup: muscleGroup,
  );
});
