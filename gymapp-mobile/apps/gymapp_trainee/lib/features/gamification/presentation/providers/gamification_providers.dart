import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/last_data.dart';
import '../../../../core/providers.dart';
import '../../data/datasources/gamification_remote_datasource.dart';
import '../../data/models/coach_page_model.dart';
import '../../data/repositories/gamification_repository.dart';

final gamificationRemoteDataSourceProvider =
    Provider<GamificationRemoteDataSource>((ref) {
  return GamificationRemoteDataSource(
      apiClient: ref.watch(apiClientProvider));
});

final gamificationRepositoryProvider =
    Provider<GamificationRepository>((ref) {
  return GamificationRepository(
    remoteDataSource: ref.watch(gamificationRemoteDataSourceProvider),
  );
});

final selectedLeaderboardTypeProvider =
    StateProvider<String>((ref) => 'attendance');

final leaderboardProvider =
    FutureProvider.autoDispose<LeaderboardModel>((ref) async {
  ref.keepForMember();
  final type = ref.watch(selectedLeaderboardTypeProvider);
  final gymId = ref.watch(authProvider).valueOrNull?.currentGymId;
  if (gymId == null) throw Exception('No active gym');
  final repo = ref.watch(gamificationRepositoryProvider);
  return repo.getLeaderboard(type, gymId: gymId);
});

/// Whether the member is asked for stars at all in this gym.
final coachRatingsOnProvider = Provider.autoDispose<bool>(
    (ref) => ref.watch(featureFlagsProvider).isEnabled(FeatureFlagKeys.ptCoachRatings));

/// Who the coach is: name, photo, a word about them, specialities.
final coachPageProvider = FutureProvider.autoDispose.family<CoachPage, String>((ref, trainerId) {
  ref.keepForMember();
  final gymId = ref.watch(authProvider.select((auth) => auth.valueOrNull?.currentGymId));
  if (gymId == null) throw Exception('No active gym');
  return ref.watch(apiClientProvider).get<CoachPage>(
        ApiEndpoints.gymTrainer(GymId(gymId), TrainerId(trainerId)),
        parser: (data) => CoachPage.fromJson(Map<String, dynamic>.from(data as Map)),
      );
});

final trainerPublicProfileProvider =
    FutureProvider.family<CoachPageModel, String>(
        (ref, trainerId) async {
  final gymId = ref.watch(authProvider).valueOrNull?.currentGymId;
  if (gymId == null) throw Exception('No active gym');
  final repo = ref.watch(gamificationRepositoryProvider);
  return repo.getTrainerPublicProfile(trainerId, gymId: gymId);
});
