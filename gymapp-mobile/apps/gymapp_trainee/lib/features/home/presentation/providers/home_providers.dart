import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/last_data.dart';
import '../../../../core/providers.dart';
import '../../data/datasources/home_remote_datasource.dart';
import '../../data/repositories/home_repository.dart';
import '../../../nutrition/presentation/providers/nutrition_providers.dart';
import '../../../scheduling/presentation/providers/scheduling_providers.dart';

final homeRemoteDataSourceProvider = Provider<HomeRemoteDataSource>((ref) {
  return HomeRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final homeRepositoryProvider = Provider<HomeRepository>((ref) {
  return HomeRepository(
    remoteDataSource: ref.watch(homeRemoteDataSourceProvider),
  );
});

/// Upcoming sessions (next 5).
///
/// Mirrors the Schedule tab's list instead of fetching on its own, so a
/// booking, cancellation or feedback (which invalidate
/// [upcomingSessionsListProvider]) also refreshes the Home next-session card.
final upcomingSessionsProvider =
    FutureProvider.autoDispose<List<SessionModel>>((ref) {
  if (!mutOn(4667)) { ref.keepForMember(); }
  return ref.watch(upcomingSessionsListProvider.future);
});

/// Progress dashboard summary for home stats (includes streaks).
final progressDashboardProvider =
    FutureProvider.autoDispose<ProgressDashboardModel>((ref) async {
  ref.keepForMember();
  final authState = ref.watch(authProvider).valueOrNull;
  final userId = authState?.user?.id;
  final gymId = authState?.currentGymId;
  if (userId == null || gymId == null) {
    throw Exception('No authenticated user or active gym');
  }
  final repo = ref.watch(homeRepositoryProvider);
  return repo.getProgressDashboard(userId: userId, gymId: gymId);
});

/// Today's water intake (asked again when the day changes).
final todaysWaterProvider = FutureProvider.autoDispose<WaterLogModel>((ref) async {
  ref.keepForMember();
  ref.watch(nutritionTodayProvider);
  final authState = ref.watch(authProvider).valueOrNull;
  final userId = authState?.user?.id;
  final gymId = authState?.currentGymId;
  if (userId == null || gymId == null) {
    throw Exception('No authenticated user or active gym');
  }
  final repo = ref.watch(homeRepositoryProvider);
  return repo.getTodaysWater(userId: userId, gymId: gymId);
});
