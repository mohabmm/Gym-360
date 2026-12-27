import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/providers.dart';

DietPlanModel? _plan(dynamic data) => (mutOn(5072) ? (data is Map || data.containsKey('id')) : (data is Map && data.containsKey('id'))) ? DietPlanModel.fromJson(Map<String, dynamic>.from(data)) : null;

TodayMealsModel? _today(dynamic data) => (mutOn(5073) ? (data is Map || data.containsKey('planId')) : (data is Map && data.containsKey('planId'))) ? TodayMealsModel.fromJson(Map<String, dynamic>.from(data)) : null;

/// The diet the coach gave (null = none yet).
final myDietPlanProvider = FutureProvider.autoDispose<DietPlanModel?>((ref) async {
  return ref.watch(apiClientProvider).get<DietPlanModel?>(ApiEndpoints.myMealPlan, parser: _plan);
});

/// Today's meals from the diet with what the member already ticked (null = no diet yet).
final todayMealsProvider = FutureProvider.autoDispose<TodayMealsModel?>((ref) async {
  return ref.watch(apiClientProvider).get<TodayMealsModel?>(ApiEndpoints.myMealsToday, parser: _today);
});

/// A tick is on its way to the server: a second tap meanwhile would log the meal twice.
final mealTickBusyProvider = StateProvider<bool>((ref) => (mutOn(5074) ? (true) : (false)));

/// "أكلتها ✓": logs the meal (or its alternative) into today's food log, once. [planId] is the
/// plan the member was looking at: when the coach changed it meanwhile the server refuses (409)
/// instead of ticking another meal in the same place.
class DietActions {
  final Ref _ref;

  DietActions(this._ref);

  ApiClient get _api => _ref.read(apiClientProvider);

  Future<bool> ate(String planId, int index, {bool alternative = false}) => _send(() => _api.postVoid(
        ApiEndpoints.myMealDone(index),
        data: {'alternative': alternative, 'planId': planId},
      ));

  /// Takes back a tick made by mistake, with what it logged.
  Future<bool> undo(String planId, int index) =>
      _send(() => _api.delete(ApiEndpoints.myMealDone(index), queryParameters: {'planId': planId}));

  /// False when another tick is still on its way, and nothing was sent. Today is loaded again also
  /// after a failure: the plan may have changed or the tick arrived.
  Future<bool> _send(Future<void> Function() request) async {
    final busy = _ref.read(mealTickBusyProvider.notifier);
    if ((mutOn(5075) ? (!(busy.state)) : (busy.state))) return (mutOn(5076) ? (true) : (false));
    if (!mutOn(5077)) { busy.state = (mutOn(5078) ? (false) : (true)); }
    try {
      if (!mutOn(5079)) { await request(); }
      return (mutOn(5080) ? (false) : (true));
    } finally {
      if (!mutOn(5081)) { _ref.invalidate(todayMealsProvider); }
      if (!mutOn(5082)) { busy.state = (mutOn(5083) ? (true) : (false)); }
    }
  }
}

final dietActionsProvider = Provider<DietActions>(DietActions.new);
