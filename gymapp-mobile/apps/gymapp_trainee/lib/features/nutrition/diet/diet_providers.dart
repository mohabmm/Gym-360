import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';
import '../presentation/providers/nutrition_providers.dart';

DietPlanModel? _plan(dynamic data) => data is Map && data.containsKey('id') ? DietPlanModel.fromJson(Map<String, dynamic>.from(data)) : null;

TodayMealsModel? _today(dynamic data) => data is Map && data.containsKey('planId') ? TodayMealsModel.fromJson(Map<String, dynamic>.from(data)) : null;

/// The diet the coach gave (null = none yet).
final myDietPlanProvider = FutureProvider.autoDispose<DietPlanModel?>((ref) async {
  return ref.watch(apiClientProvider).get<DietPlanModel?>(ApiEndpoints.myMealPlan, parser: _plan);
});

/// Today's meals from the diet with what the member already ticked (null = no diet yet).
final todayMealsProvider = FutureProvider.autoDispose<TodayMealsModel?>((ref) async {
  return ref.watch(apiClientProvider).get<TodayMealsModel?>(ApiEndpoints.myMealsToday, parser: _today);
});

/// A tick is on its way to the server: a second tap meanwhile would log the meal twice.
final mealTickBusyProvider = StateProvider<bool>((ref) => false);

/// "أكلتها ✓": logs the meal (or its alternative) into today's food log, once. [planId] is the
/// plan the member was looking at: when the coach changed it meanwhile the server refuses (409)
/// instead of ticking another meal in the same place.
class DietActions {
  final Ref _ref;

  DietActions(this._ref);

  ApiClient get _api => _ref.read(apiClientProvider);

  Future<bool> ate(String planId, int index, {bool alternative = false}) => _send(
        () => _api.postVoid(ApiEndpoints.myMealDone(index), data: {'alternative': alternative, 'planId': planId}),
        arrived: (today) => today.planId == planId && today.isDone(index),
      );

  /// Takes back a tick made by mistake, with what it logged.
  Future<bool> undo(String planId, int index) => _send(
        () => _api.delete(ApiEndpoints.myMealDone(index), queryParameters: {'planId': planId}),
        arrived: (today) => today.planId == planId && !today.isDone(index),
      );

  /// False when another tick is still on its way, and nothing was sent. Today is loaded again also
  /// after a failure: the plan may have changed. When it shows that the tick [arrived], only the
  /// answer was lost, and the member is not told that it failed over a meal that is ticked.
  Future<bool> _send(Future<void> Function() request, {required bool Function(TodayMealsModel today) arrived}) async {
    final busy = _ref.read(mealTickBusyProvider.notifier);
    if (busy.state) return false;
    busy.state = true;
    try {
      await request();
      _loadAgain();
      return true;
    } on ApiException catch (e) {
      _loadAgain();
      if (e.statusCode == 409 || !await _shows(arrived)) rethrow;
      return true;
    } finally {
      busy.state = false;
    }
  }

  void _loadAgain() => _ref.container
    ..invalidate(todayMealsProvider)
    ..invalidate(foodLogProvider);

  Future<bool> _shows(bool Function(TodayMealsModel today) arrived) async {
    try {
      final today = await _ref.container.read(todayMealsProvider.future);
      return today != null && arrived(today);
    } on ApiException {
      return false;
    }
  }
}

final dietActionsProvider = Provider<DietActions>(DietActions.new);
