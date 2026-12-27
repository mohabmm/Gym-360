import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

import 'helpers/sample_payloads.dart';
import 'helpers/test_api_client.dart';

/// Covers ClientNutritionViewScreen.
void main() {
  late TestApiClient t;

  setUp(() {
    t = buildTestApiClient();
  });

  group('Food database', () {
    test('GET /nutrition/food-database returns FoodItemModel list', () async {
      t.adapter.onGet(
        ApiEndpoints.foodDatabase,
        respond: (_) => t.adapter.ok([Samples.foodItem()]),
      );

      final items = await t.apiClient.get<List<FoodItemModel>>(
        ApiEndpoints.foodDatabase,
        parser: (data) => (data as List<dynamic>)
            .map((e) =>
                FoodItemModel.fromFoodDatabaseJson(e as Map<String, dynamic>))
            .toList(),
      );

      expect(t.onlyRequest.path, '/api/v1/nutrition/food-database');
      expect(items.single.name, 'Ful medames');
    });
  });

  group('ClientNutritionViewScreen', () {
    test('GET /nutrition/clients/{clientId}/food-log returns log', () async {
      t.adapter.onGet(
        ApiEndpoints.clientFoodLog(kClient),
        respond: (_) => t.adapter.ok({
          'entries': [],
          'totalCalories': 0,
        }),
      );

      final data = await t.apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.clientFoodLog(kClient),
        parser: (d) => d as Map<String, dynamic>,
      );

      expect(t.onlyRequest.path,
          '/api/v1/nutrition/clients/$kClientId/food-log');
      expect(data['totalCalories'], 0);
    });
  });
}
