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
    expect(draft.toJson()['target'], {'calories': 1300, 'proteinGrams': 27, 'carbsGrams': 280, 'fatGrams': 0});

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
  test('a meal moved to another time of day is not called by its old name', () {
    final draft = DietDraft.fromPlan(planWith({'saturday': [mealJson('Lunch', 'الغدا: فول وبيض')]}));
    final meal = draft.meals.single;
    expect(meal.title(true), 'الغدا: فول وبيض');

    meal.type = 'dinner';
    expect(meal.title(true), 'العشا: فول مدمس');
  });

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

  test('a meal keeps its name with a new note, and is named again when its foods or amounts change', () {
    final meal = DietDraft.fromPlan(planWith({'saturday': [mealJson('Breakfast', 'الفطار: فول كتير')]})).meals.single
      ..note = 'بدري';
    expect(meal.title(true), 'الفطار: فول كتير');

    meal.plate.foods[0] = meal.plate.foods[0].withQuantity(50);
    expect(meal.title(true), 'الفطار: فول مدمس');
    meal.plate.foods.addAll([rice.portion, bread.portion, chicken.portion, const DietFoodModel.typed('مخلل')]);
    expect(meal.title(true), 'الفطار: فول مدمس ورز مطبوخ وعيش بلدي و2 كمان');
  });

  test('a new target scales the macros; a target that was the meals total follows them', () {
    final draft = DietDraft.fromPlan(planWith({'saturday': [mealJson('Lunch', 'غدا')]}))..targetCalories = 800 * 4;
    expect(draft.toJson()['target'], {'calories': 3200, 'proteinGrams': 280, 'carbsGrams': 310, 'fatGrams': 90});

    final own = DietDraft.fromPlan(planWith({'saturday': [mealJson('Lunch', 'غدا', kcal: 1200)]}, calories: 1200, macros: 0));
    expect(own.targetCalories, isNull, reason: "it was the meals' own total");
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
    for (final (typed, food) in [('أرز', 'رز مطبوخ'), ('دجاج', 'فراخ مشوية'), ('خبز', 'عيش بلدي'), ('عيشة', 'عيش بلدي')]) {
      expect(finder.search(typed).map((f) => f.nameAr), [food], reason: typed);
    }
  });

  test('a typed line becomes the known food when it is one, else stays as written', () {
    expect(finder.read(' رز مطبوخ ')!.calories, 195);
    expect(finder.read('فراخ')!.name, 'فراخ مشوية (Grilled chicken)', reason: 'the only one it fits');
    expect(const DietFoodFinder([chicken, breaded]).read('فراخ'), isNull, reason: 'two fit: the coach picks');
    final typed = finder.read('طبق كشري صغير')!;
    expect((typed.isTyped, typed.name), (true, 'طبق كشري صغير'));
  });

  test('− and + move grams by a serving and pieces by their own step', () {
    expect((finder.stepUp(rice.portion), finder.stepDown(rice.portion)), (50, 50));
    expect((finder.stepUp(bread.portion), finder.stepDown(bread.portion)), (0.25, 0.25));
    for (final grams in <double>[20, 60, 90, 100, 150]) {
      final up = rice.portion.withQuantity(grams + finder.stepUp(rice.portion.withQuantity(grams)));
      expect(up.quantity - finder.stepDown(up), grams, reason: '− takes back what + added to $grams');
    }
  });
}

void _counting() {
  MealDraft meal(String type, double grams, {Set<int>? days}) =>
      MealDraft(type: type, plate: PlateDraft([rice.portion.withQuantity(grams)]), days: days);

  test('what a meal can take is what its fullest day has, with the meal itself not counted', () {
    final lunch = meal('lunch', 100, days: {6, 0});
    final draft = DietDraft.blank(name: 'خطة')
      ..targetCalories = 1600
      ..add(lunch)
      ..add(meal('dinner', 1000, days: {0}));
    expect(draft.roomFor(lunch, {6}), 1600);
    expect(draft.roomFor(lunch, {6, 0}), 300, reason: 'Sunday has a dinner of 1300');
    expect(draft.leftOn(0), 170);

    draft.add(MealDraft(type: 'snack', plate: PlateDraft([const DietFoodModel.typed('كشري')]), days: {6}));
    expect(draft.roomFor(lunch, {6, 0}), isNull, reason: 'the koshary has no calories to count');
  });

  test('a new plan waits for its main meals in the order they are eaten; a full day waits for none', () {
    final draft = DietDraft.blank(name: 'خطة')..add(meal('lunch', 100));
    expect([for (final (type, written) in draft.placesOn(3)) (type, written != null)],
        [('breakfast', false), ('lunch', true), ('dinner', false)]);
    for (var i = 0; i < 9; i++) {
      draft.add(meal('snack', 10));
    }
    expect(draft.isFullOn(3), isTrue);
    expect(draft.missingOn(3), isEmpty);
  });
}

void main() {
  group('writing', _writing);
  group('changing', _changing);
  group('counting', _counting);
  group('finding a food', _finding);
}
