import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../data/datasources/nutrition_remote_datasource.dart';
import '../../data/repositories/nutrition_repository.dart';

final nutritionRemoteDataSourceProvider =
    Provider<NutritionRemoteDataSource>((ref) {
  return NutritionRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final nutritionRepositoryProvider = Provider<NutritionRepository>((ref) {
  return NutritionRepository(
    remoteDataSource: ref.watch(nutritionRemoteDataSourceProvider),
  );
});

/// The clock the "today" key reads; replaced in tests.
final nutritionClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Today's date. It moves on at midnight and is read again when the member comes back to the
/// app: the food and water logs used to stay on the day the screen was first opened.
final nutritionTodayProvider = Provider<DateTime>((ref) {
  final now = ref.watch(nutritionClockProvider)();
  final today = DateTime(now.year, now.month, now.day);
  final atMidnight = Timer(DateTime(now.year, now.month, now.day + 1).difference(now), ref.invalidateSelf);
  ref.onDispose(atMidnight.cancel);
  return today;
});

final selectedNutritionDateProvider =
    StateProvider<DateTime>((ref) => ref.watch(nutritionTodayProvider));

final foodLogProvider = FutureProvider<FoodLogModel>((ref) async {
  final date = ref.watch(selectedNutritionDateProvider);
  final authState = ref.watch(authProvider).valueOrNull;
  final userId = authState?.user?.id;
  final gymId = authState?.currentGymId;
  if (userId == null || gymId == null) {
    throw Exception('No authenticated user or active gym');
  }
  final repo = ref.watch(nutritionRepositoryProvider);
  return repo.getFoodLog(
    DailyLogQuery(userId: userId, gymId: gymId, date: date),
  );
});

final waterLogProvider = FutureProvider<WaterLogModel>((ref) async {
  final date = ref.watch(selectedNutritionDateProvider);
  final authState = ref.watch(authProvider).valueOrNull;
  final userId = authState?.user?.id;
  final gymId = authState?.currentGymId;
  if (userId == null || gymId == null) {
    throw Exception('No authenticated user or active gym');
  }
  final repo = ref.watch(nutritionRepositoryProvider);
  return repo.getWaterLog(
    DailyLogQuery(userId: userId, gymId: gymId, date: date),
  );
});

/// Forgotten when the sheet closes: opened again it has an empty search box, so no old foods.
final foodSearchQueryProvider = StateProvider.autoDispose<String>((ref) => '');

final foodSearchResultsProvider =
    FutureProvider.autoDispose<List<FoodItemModel>>((ref) async {
  final query = ref.watch(foodSearchQueryProvider);
  if (query.isEmpty) return [];
  final repo = ref.watch(nutritionRepositoryProvider);
  return repo.searchFoodItems(query);
});
