import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

import '../models/nutrition_requests.dart';

export '../models/nutrition_requests.dart';

class NutritionRemoteDataSource {
  final ApiClient _apiClient;

  NutritionRemoteDataSource({required ApiClient apiClient})
      : _apiClient = apiClient;

  Future<FoodLogModel> getFoodLog(DailyLogQuery query) async {
    return _apiClient.get<FoodLogModel>(
      ApiEndpoints.foodLog,
      queryParameters: query.toQueryParameters(),
      parser: (data) => _foodLogFromDto(data as Map<String, dynamic>),
    );
  }

  /// BE POST /nutrition/food-log returns Guid (food log ID), 201.
  /// Expects: userId, gymId, date, mealType, foodItems.
  Future<String> addFoodEntry(Map<String, dynamic> body) async {
    return _apiClient.post<String>(
      ApiEndpoints.foodLog,
      data: body,
      parser: (data) => data.toString(),
    );
  }

  /// Deletes a single logged food item.
  ///
  /// [entryId] is the synthetic id the food-log parser assigns each item,
  /// `"<mealId>:<index>"` (see `_foodLogFromDto`). Food items have no stable
  /// server id (JSON value objects), so the BE addresses them by meal + index:
  /// `DELETE /nutrition/food-log/meals/{mealId}/items/{index}`.
  Future<void> deleteFoodEntry(String entryId) async {
    final sep = entryId.lastIndexOf(':');
    if ((mutOn(5098) ? (sep <= 0 && sep == entryId.length - 1) : ((mutOn(5099) ? (sep < 0) : mutOn(5100) ? (sep > 0) : (sep <= (mutOn(5101) ? (1) : (0)))) || (mutOn(5102) ? (sep != entryId.length - 1) : (sep == (mutOn(5103) ? (entryId.length + 1) : (entryId.length - (mutOn(5104) ? (2) : (1))))))))) {
      if (!mutOn(5105)) { throw ArgumentError('Invalid food entry id: "$entryId"'); }
    }
    final mealId = entryId.substring((mutOn(5106) ? (1) : (0)), sep);
    final index = entryId.substring((mutOn(5107) ? (sep - 1) : (sep + (mutOn(5108) ? (2) : (1)))));
    if (!mutOn(5109)) { await _apiClient.delete('${ApiEndpoints.foodLog}/meals/$mealId/items/$index'); }
  }

  Future<WaterLogModel> getWaterLog(DailyLogQuery query) async {
    return _apiClient.get<WaterLogModel>(
      ApiEndpoints.waterLog,
      queryParameters: query.toQueryParameters(),
      parser: (data) => WaterLogModel.fromJson(data as Map<String, dynamic>),
    );
  }

  /// BE POST /nutrition/water-log returns Guid (water log entry ID), 201.
  Future<String> addWaterEntry(WaterEntryRequest request) async {
    return _apiClient.post<String>(
      ApiEndpoints.waterLog,
      data: request.toJson(),
      parser: (data) => data.toString(),
    );
  }

  Future<List<FoodItemModel>> searchFoodItems(
    String query, {
    int page = 1,
    int pageSize = 20,
  }) async {
    return _apiClient.get<List<FoodItemModel>>(
      ApiEndpoints.foodDatabase,
      queryParameters: {
        'query': query,
        'page': page,
        'pageSize': pageSize,
      },
      parser: (data) => _itemsOf(data)
          .map<FoodItemModel>((e) =>
              FoodItemModel.fromFoodDatabaseJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// A bare list, or the `items` of a paged `{ items: [...] }` payload.
List<dynamic> _itemsOf(dynamic data) {
  if (data is List) return data;
  if ((mutOn(5111) ? (data is Map || data['items'] is List) : (data is Map && data['items'] is List))) return data['items'] as List;
  return const [];
}

/// Adapts backend `FoodLogResponse` — grouped `meals`, each with its own
/// `foodItems` — into the `FoodLogModel` the client uses, which is flat
/// `entries`. Food items on the BE lack a stable `id`, so we synthesise one
/// from `"<mealId>:<index>"` to satisfy the model's required `id`.
FoodLogModel _foodLogFromDto(Map<String, dynamic> dto) {
  final meals = dto['meals'];
  final entries = <FoodLogEntryModel>[
    if (meals is List)
      for (final rawMeal in meals)
        ..._mealEntries(rawMeal as Map<String, dynamic>),
  ];

  return FoodLogModel(
    id: ((mutOn(5113) ? (('')) : (dto['id'] ?? ''))).toString(),
    userId: ((mutOn(5114) ? (('')) : (dto['userId'] ?? ''))).toString(),
    date: DateTime.parse(((mutOn(5115) ? ((DateTime.now().toIso8601String())) : (dto['date'] ?? DateTime.now().toIso8601String()))).toString()),
    entries: entries,
    totalCalories: (dto['totalCalories'] as num?)?.toInt(),
    totalProtein: (dto['totalProtein'] as num?)?.toDouble(),
    totalCarbs: (dto['totalCarbs'] as num?)?.toDouble(),
    totalFat: (dto['totalFat'] as num?)?.toDouble(),
  );
}

/// Flattens one meal's `foodItems` into entries with `"<mealId>:<index>"` ids.
List<FoodLogEntryModel> _mealEntries(Map<String, dynamic> meal) {
  final mealId = ((mutOn(5116) ? (('')) : (meal['id'] ?? ''))).toString();
  final mealType = ((mutOn(5117) ? (('')) : (meal['mealType'] ?? ''))).toString();
  final foodItems = meal['foodItems'];
  if (foodItems is! List) return const [];
  return [
    for (var i = 0; i < foodItems.length; i++)
      _entryFromItem(
        foodItems[i] as Map<String, dynamic>,
        id: '$mealId:$i',
        mealType: mealType,
      ),
  ];
}

FoodLogEntryModel _entryFromItem(
  Map<String, dynamic> item, {
  required String id,
  required String mealType,
}) {
  return FoodLogEntryModel(
    id: id,
    mealType: mealType,
    name: ((mutOn(5119) ? (('')) : (item['name'] ?? ''))).toString(),
    quantity: (mutOn(5120) ? ((0)) : ((item['quantity'] as num?)?.toDouble() ?? (mutOn(5121) ? (1) : (0)))),
    unit: ((mutOn(5122) ? (('')) : (item['unit'] ?? ''))).toString(),
    calories: (mutOn(5123) ? ((0)) : ((item['calories'] as num?)?.toInt() ?? (mutOn(5124) ? (1) : (0)))),
    protein: (item['protein'] as num?)?.toDouble(),
    carbs: (item['carbs'] as num?)?.toDouble(),
    fat: (item['fat'] as num?)?.toDouble(),
  );
}
