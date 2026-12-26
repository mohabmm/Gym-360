import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainee/features/nutrition/domain/meal_groups.dart';
import 'package:gymapp_trainee/features/nutrition/presentation/providers/nutrition_providers.dart';

FoodLogEntryModel _entry(String id, String mealType) =>
    FoodLogEntryModel(id: id, mealType: mealType, name: id, quantity: 100, unit: 'g', calories: 100);

void main() {
  test('entries are listed under their meal however the server spells it, in eating order', () {
    final groups = entriesByMeal([
      _entry('tea', 'Snack'),
      _entry('eggs', 'Breakfast'),
      _entry('rice', 'LUNCH'),
      _entry('foul', 'breakfast'),
      _entry('shake', 'PostWorkout'),
    ]);

    expect(groups.keys, ['breakfast', 'lunch', 'snack', 'postworkout'], reason: 'an unknown meal is kept, last');
    expect(groups['breakfast']!.map((e) => e.id), ['eggs', 'foul']);
    expect(mealTypeLabel('Breakfast', true), 'الإفطار');
    expect(mealTypeLabel('PostWorkout', false), 'PostWorkout');
  });

  test('the food and water logs move to the new day when the member comes back the next morning', () {
    var now = DateTime(2026, 12, 26, 23, 50);
    final container = ProviderContainer(overrides: [nutritionClockProvider.overrideWithValue(() => now)]);
    addTearDown(container.dispose);
    container.listen(selectedNutritionDateProvider, (_, __) {});
    expect(container.read(selectedNutritionDateProvider), DateTime(2026, 12, 26));

    // Next morning the app is opened again: "today" is read again (it is one of the live providers).
    now = DateTime(2026, 12, 27, 8);
    container.invalidate(nutritionTodayProvider);

    expect(container.read(selectedNutritionDateProvider), DateTime(2026, 12, 27));
  });
}
