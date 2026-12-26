import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:gymapp_trainer/features/nutrition/diet/diet_draft.dart';
import 'package:gymapp_trainer/features/nutrition/diet/diet_foods.dart';

import 'diet_fixtures.dart';

List<String> _typesOf(DietDraft d) => [for (final m in d.meals) m.type];

Map<String, dynamic> _dayJson(DietDraft d, String day) =>
    (d.toJson()['days'] as List).cast<Map<String, dynamic>>().firstWhere((x) => x['dayOfWeek'] == day);

void _writing() {
  test('a meal written once is sent for all seven days, named from its foods', () {
    final draft = DietDraft.blank(name: 'خطة أكل مخصوصة')
      ..add(MealDraft(type: 'lunch', plate: PlateDraft([rice.portion, chicken.portion])));

    final json = draft.toJson();
    expect((json['days'] as List).map((d) => (d as Map)['dayOfWeek']),
        ['saturday', 'sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday']);
    final meal = (_dayJson(draft, 'friday')['meals'] as List).single as Map;
    expect(meal['name'], 'الغدا: رز مطبوخ وفراخ مشوية');
    expect(meal['nameEn'], 'Lunch: Cooked rice, Grilled chicken');
    expect((meal['swap'], meal['note']), (null, null));
    expect((meal['foods'] as List).first, containsPair('quantity', 150.0));
    expect(json['isEdit'], false);
  });

  test('meals keep the order they are eaten in, whatever order they are written in', () {
    final draft = DietDraft.blank(name: 'خطة');
    for (final type in ['dinner', 'snack', 'breakfast', 'snack', 'lunch']) {
      draft.add(MealDraft(type: type));
    }
    expect(_typesOf(draft), ['breakfast', 'lunch', 'snack', 'snack', 'dinner']);
  });

  test("no target typed: the meals' total is the target, unless a food has no calories or it is too low", () {
    final draft = DietDraft.blank(name: 'خطة')
      ..add(MealDraft(type: 'lunch', plate: PlateDraft([rice.portion.withQuantity(1000)])));
    expect(draft.mealsTotal, 1300);
    expect((draft.toJson()['target'] as Map)['calories'], 1300);

    draft.add(MealDraft(type: 'dinner', plate: PlateDraft([const DietFoodModel.typed('شوربة عدس')])));
    expect(draft.toJson()['target'], isNull, reason: 'the soup has calories the app does not know');

    final light = DietDraft.blank(name: 'خطة')..add(MealDraft(type: 'lunch', plate: PlateDraft([rice.portion])));
    expect(light.toJson()['target'], isNull, reason: 'one meal of 195 kcal is not a day');
  });

  test('a plan needs a name, a meal with food and a target in range', () {
    final draft = DietDraft.blank(name: 'خطة');
    expect(draft.isValid, isFalse);
    draft.add(MealDraft(type: 'lunch', plate: PlateDraft([rice.portion])));
    expect(draft.isValid, isTrue);
    draft.targetCalories = 700;
    expect((draft.isValid, draft.isTargetValid), (false, false));
  });
}

void _changing() {
  test('the same meal on several days loads as one meal, a different one on its own days', () {
    final draft = DietDraft.fromPlan(planWith({
      'saturday': [mealJson('Breakfast', 'فطار')],
      'sunday': [mealJson('Breakfast', 'فطار')],
      'monday': [mealJson('Breakfast', 'فطار تاني')],
    }));

    expect([for (final m in draft.meals) m.days], [{6, 0}, {1}]);
    expect((draft.isEdit, draft.isEveryDay, draft.targetCalories), (true, false, 1600));
    expect((_dayJson(draft, 'sunday')['meals'] as List).single, containsPair('name', 'فطار'));
  });

  test('new foods give the meal a new name; a new amount or note keeps it', () {
    final meal = DietDraft.fromPlan(planWith({'saturday': [mealJson('Breakfast', 'الفطار: فول')]})).meals.single;

    meal.plate.foods[0] = meal.plate.foods[0].withQuantity(200);
    expect(meal.title(true), 'الفطار: فول');
    meal.plate.foods.add(rice.portion);
    expect(meal.title(true), 'الفطار: فول مدمس ورز مطبوخ');
  });

  test('a new target scales the macros; a target that was the meals total follows them', () {
    final draft = DietDraft.fromPlan(planWith({'saturday': [mealJson('Lunch', 'غدا')]}))..targetCalories = 800 * 4;
    expect(draft.toJson()['target'], {'calories': 3200, 'proteinGrams': 280, 'carbsGrams': 310, 'fatGrams': 90});

    final own = DietDraft.fromPlan(planWith({'saturday': [mealJson('Lunch', 'غدا', kcal: 1200)]}, calories: 1200, macros: 0));
    expect(own.targetCalories, isNull);
    own.meals.single.plate.foods.add(rice.portion.withQuantity(300));
    expect((own.toJson()['target'] as Map)['calories'], 1590);
  });

  test('one day changed on its own leaves the meal as it was on the other days', () {
    final draft = DietDraft.blank(name: 'خطة')..add(MealDraft(type: 'lunch', plate: PlateDraft([rice.portion])));

    final friday = draft.splitOff(draft.meals.single, 5);
    draft.replace(friday, friday.copy()..plate.foods.add(chicken.portion));

    expect(((_dayJson(draft, 'friday')['meals'] as List).single as Map)['foods'], hasLength(2));
    expect(((_dayJson(draft, 'monday')['meals'] as List).single as Map)['foods'], hasLength(1));
  });
}

void _finding() {
  const finder = DietFoodFinder([rice, chicken, bread]);

  test('a food is found however it is spelled, in Arabic or English', () {
    for (final typed in ['فراخ مشويه', 'مشوية', 'CHICKEN', 'فِراخ']) {
      expect(finder.search(typed).single.nameEn, 'Grilled chicken', reason: typed);
    }
    expect(finder.search('كشري'), isEmpty);
  });

  test('a typed line becomes the known food when it is one, else stays as written', () {
    expect(finder.read(' رز مطبوخ ').calories, 195);
    final typed = finder.read('طبق كشري صغير');
    expect((typed.isTyped, typed.name), (true, 'طبق كشري صغير'));
  });

  test('− and + move grams by a serving and pieces by their own step', () {
    expect(finder.stepOf(rice.portion), 50);
    expect(finder.stepOf(rice.portion.withQuantity(30)), 10);
    expect(finder.stepOf(bread.portion), 0.25);
  });
}

void main() {
  group('writing', _writing);
  group('changing', _changing);
  group('finding a food', _finding);
}
