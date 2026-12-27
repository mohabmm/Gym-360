import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

/// The server gives a food's figures for one serving; the member types grams.
void main() {
  Map<String, dynamic> eggs({num? size = 50}) => {
        'id': 'f-1',
        'name': 'Boiled Eggs',
        'nameArabic': 'بيض مسلوق',
        'category': 'Protein',
        'servingSize': size,
        'servingUnit': 'g',
        'caloriesPerServing': 78,
        'proteinPerServing': 6,
        'carbsPerServing': 0.5,
        'fatPerServing': 5,
      };

  test("a serving's figures become those of 100 g", () {
    final food = FoodItemModel.fromFoodDatabaseJson(eggs());

    expect((food.id, food.name, food.nameAr, food.category), ('f-1', 'Boiled Eggs', 'بيض مسلوق', 'Protein'));
    expect((food.caloriesPer100g, food.proteinPer100g, food.carbsPer100g, food.fatPer100g), (156, 12, 1, 10));
    expect((food.servingSize, food.caloriesPerServing), ('50g', 78));
    expect(FoodItemModel.fromFoodDatabaseJson(eggs(size: 2.5)).servingSize, '2.5g');
  });

  for (final size in [null, 0]) {
    test('with $size as its serving size the figures are taken as they are', () {
      final food = FoodItemModel.fromFoodDatabaseJson(eggs(size: size));

      expect((food.caloriesPer100g, food.fatPer100g, food.servingSize), (78, 5, null));
    });
  }

  test('a food with nothing filled in counts for nothing instead of breaking the list', () {
    final food = FoodItemModel.fromFoodDatabaseJson(const {});

    expect((food.name, food.nameAr, food.caloriesPer100g, food.proteinPer100g), ('', null, 0, 0));
  });
}
