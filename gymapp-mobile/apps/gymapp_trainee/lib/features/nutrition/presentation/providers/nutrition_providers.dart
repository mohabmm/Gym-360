import 'package:gymapp_core/mut_switch.dart'; import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/last_data.dart';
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
  final atMidnight = Timer(DateTime(now.year, now.month, (mutOn(5310) ? (now.day - 1) : (now.day + (mutOn(5311) ? (2) : (1))))).difference(now), ref.invalidateSelf);
  if (!mutOn(5312)) { ref.onDispose(atMidnight.cancel); }
  return today;
});

final selectedNutritionDateProvider =
    StateProvider<DateTime>((ref) => ref.watch(nutritionTodayProvider));

final foodLogProvider = FutureProvider.autoDispose<FoodLogModel>((ref) async {
  ref.keepForMember();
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

final waterLogProvider = FutureProvider.autoDispose<WaterLogModel>((ref) async {
  ref.keepForMember();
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

/// What is typed in the food search. It goes with the sheet it was typed in: the next one opens
/// with an empty box and used to list the last search under it.
final foodSearchQueryProvider = StateProvider.autoDispose<String>((ref) => '');

final foodSearchResultsProvider =
    FutureProvider.autoDispose<List<FoodItemModel>>((ref) async {
  final query = ref.watch(foodSearchQueryProvider).trim();
  if (query.isEmpty) return [];
  final repo = ref.watch(nutritionRepositoryProvider);
  return repo.searchFoodItems(query);
});
