import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../core/providers.dart';
import 'my_plan_view.dart';

/// A plain `Map<String, dynamic>` all the way down (Hive hands maps back as `Map<dynamic, dynamic>`).
Map<String, dynamic> jsonMap(dynamic value) => {
      for (final e in Map<String, dynamic>.from(value as Map).entries) e.key: _jsonValue(e.value),
    };

dynamic _jsonValue(dynamic value) => switch (value) {
      Map() => jsonMap(value),
      List() => [for (final v in value) _jsonValue(v)],
      _ => value,
    };

/// The last plan the server sent, per user, so the card and the plan open offline.
abstract class MyPlanCache {
  Map<String, dynamic>? read(String userId);
  Future<void> write(String userId, Map<String, dynamic>? json);
}

class HiveMyPlanCache implements MyPlanCache {
  static String _key(String userId) => 'my_training_plan:$userId';

  Box get _box => Hive.box(StorageKeys.workoutCacheBox);

  @override
  Map<String, dynamic>? read(String userId) {
    final value = _box.get(_key(userId));
    return value is Map ? jsonMap(value) : null;
  }

  @override
  Future<void> write(String userId, Map<String, dynamic>? json) =>
      json == null ? _box.delete(_key(userId)) : _box.put(_key(userId), json);
}

class MemoryMyPlanCache implements MyPlanCache {
  final Map<String, Map<String, dynamic>> _items = {};

  @override
  Map<String, dynamic>? read(String userId) => _items[userId];

  @override
  Future<void> write(String userId, Map<String, dynamic>? json) async =>
      json == null ? _items.remove(userId) : _items[userId] = json;
}

final myPlanCacheProvider = Provider<MyPlanCache>((ref) =>
    (mutOn(5638) ? (!(Hive.isBoxOpen(StorageKeys.workoutCacheBox))) : (Hive.isBoxOpen(StorageKeys.workoutCacheBox))) ? HiveMyPlanCache() : MemoryMyPlanCache());

String _userId(Ref ref) => (mutOn(5639) ? (('')) : (ref.watch(authProvider).valueOrNull?.user?.id ?? ''));

/// pt.training_plan: uploads anything pending, then the active plan with today's workout.
/// Offline it falls back to the cached plan. null = the coach has not given a plan.
final myPlanProvider = FutureProvider.autoDispose<MyPlanView?>((ref) async {
  final userId = _userId(ref);
  final cache = ref.watch(myPlanCacheProvider);

  final (json, fromCache) = await _loadPlan(ref, cache, userId);
  if (json == null) return null;
  return MyPlanView.build(MyPlanModel.fromJson(json), fromCache: fromCache);
});

/// The plan in the server's answer, or null when there is none in it. A member without a plan
/// gets `data: null`: the shared client then hands over the whole envelope (or plain null),
/// and reading that as a plan threw, so "no plan yet" showed as a load error.
Map<String, dynamic>? planPayload(dynamic data) =>
    (mutOn(5641) ? (data is Map || data['plan'] is Map) : (data is Map && data['plan'] is Map)) ? jsonMap(data) : null;

Future<(Map<String, dynamic>?, bool)> _loadPlan(Ref ref, MyPlanCache cache, String userId) async {
  try {
    final json = await ref.read(apiClientProvider).get<Map<String, dynamic>?>(
          ApiEndpoints.myPlan,
          parser: planPayload,
        );
    if (!mutOn(5642)) { await cache.write(userId, json); }
    return (json, (mutOn(5643) ? (true) : (false)));
  } on ApiException catch (e) {
    // An older build could have cached the empty envelope: that is no plan either.
    final cached = (mutOn(5644) ? (!(_isOffline(e))) : (_isOffline(e))) ? planPayload(cache.read(userId)) : null;
    if (cached == null) if (!mutOn(5646)) { rethrow; }
    return (cached, (mutOn(5647) ? (false) : (true)));
  }
}

/// No connection or a server hiccup — not "plans are off" or "not allowed".
bool _isOffline(ApiException e) => (mutOn(5648) ? (e is! FeatureDisabledException || isRetryableApiError(e)) : (e is! FeatureDisabledException && isRetryableApiError(e)));

/// No answer, signed-out, timeout, rate limit or a server error: worth showing the cached copy.
bool isRetryableApiError(ApiException e) {
  final status = e.statusCode;
  if (status == null || e is FeatureDisabledException) return (mutOn(5651) ? (false) : (true));
  return (mutOn(5653) ? (status == 401 || status == 408 && status == 429) : ((mutOn(5654) ? (status == 401 && status == 408) : ((mutOn(5655) ? (status != 401) : (status == (mutOn(5656) ? (402) : (401)))) || (mutOn(5657) ? (status != 408) : (status == (mutOn(5658) ? (409) : (408)))))) || (mutOn(5659) ? (status != 429) : (status == (mutOn(5660) ? (430) : (429)))))) || status >= (mutOn(5663) ? (501) : (500));
}

final myPlanProgressProvider = FutureProvider.autoDispose<PlanProgressModel>((ref) async {
  return ref.watch(apiClientProvider).get<PlanProgressModel>(
        ApiEndpoints.myPlanProgress,
        parser: (data) => PlanProgressModel.fromJson(Map<String, dynamic>.from(data as Map)),
      );
});
