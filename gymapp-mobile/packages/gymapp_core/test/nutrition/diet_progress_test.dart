import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

TodayMealsModel _today({required int target, int eaten = 0, List<bool> done = const []}) => TodayMealsModel(
      planId: 'p',
      planName: '',
      targetCalories: target,
      eatenCalories: eaten,
      meals: [for (final (i, d) in done.indexed) TodayMealModel(index: i, meal: const DietMealModel(mealType: 'lunch', name: 'غدا'), done: d)],
    );

void main() {
  test("today's ring fills by calories, by meals when there is no target, and never past full", () {
    expect(_today(target: 2000, eaten: 500, done: [true, false]).progress, 0.25);
    expect(_today(target: 0, done: [true, false, false, false]).progress, 0.25);
    expect(_today(target: 2000, eaten: 2600, done: [true, true]).progress, 1);
    expect(_today(target: 2000, eaten: 500).progress, 0, reason: 'no meals today');
  });

  test("the coach reads the client's week: meals eaten out of planned, on the days that had a plan", () {
    final diet = ClientDietModel.fromJson({
      'lastWeek': [
        {'date': '2026-12-20', 'mealsDone': 0, 'mealsPlanned': 0},
        {'date': '2026-12-21', 'mealsDone': 3, 'mealsPlanned': 5},
        {'date': '2026-12-22', 'mealsDone': 0, 'mealsPlanned': 5},
      ],
    });

    expect((diet.mealsDone, diet.mealsPlanned), (3, 10));
    expect(diet.daysOnPlan.map((d) => d.date.day), [21, 22], reason: 'a planned day with nothing eaten still counts');
  });

  test('another amount of a food scales its calories and every macro', () {
    const rice = DietFoodModel(name: 'رز (Rice)', quantity: 100, unit: 'g', calories: 130, protein: 2.7, carbs: 28, fat: 0.4);

    expect(rice.withQuantity(250).toJson(),
        {'name': 'رز (Rice)', 'quantity': 250, 'unit': 'g', 'calories': 325, 'protein': 6.8, 'carbs': 70, 'fat': 1});
    expect(const DietFoodModel(name: 'رز', quantity: 0, unit: 'g', calories: 130).withQuantity(50).calories, 0);
  });

  test('a swap that is only offered does not replace the planned meal until it was eaten', () {
    const meal = DietMealModel(mealType: 'lunch', name: 'فراخ');
    const swap = DietMealModel(mealType: 'lunch', name: 'كفتة');

    String plate({required bool done, required bool ateSwap}) =>
        TodayMealModel(index: 0, meal: meal, alternative: swap, done: done, ateAlternative: ateSwap).plate.name;

    expect(
      [plate(done: false, ateSwap: true), plate(done: true, ateSwap: false), plate(done: true, ateSwap: true)],
      ['فراخ', 'فراخ', 'كفتة'],
    );
    expect(TodayMealModel.fromJson(const {'index': 0}).done, isFalse, reason: 'a reply without the tick is not eaten');
  });

  test("a day's calories are the planned meals added up, and a plan with fewer than 7 days has days to pick", () {
    const day = DietDayModel(dayOfWeek: 'Saturday', meals: [
      DietMealModel(mealType: 'breakfast', name: 'فول', calories: 400),
      DietMealModel(mealType: 'lunch', name: 'فراخ', calories: 700),
    ]);

    expect(day.calories, 1100);
    expect(const DietPlanModel(id: 'p', name: '', days: [day, day]).isSameEveryDay, isFalse);
    expect((const DietPlanModel(id: 'p', name: '').hasMacros, const DietPlanModel(id: 'p', name: '', fatGrams: 1).hasMacros), (false, true));
  });

  test('goals are read whatever their letter case, and an unknown one is "any goal"', () {
    expect(['FatLoss', 'fatloss', 'MuscleGain', 'x', null].map(DietGoal.parse),
        [DietGoal.fatLoss, DietGoal.fatLoss, DietGoal.muscleGain, null, null]);
  });

  test('a ready diet is named and described in the language of the screen, in English when Arabic is missing', () {
    ReadyDietSummaryModel diet(String nameAr, String aboutAr) => ReadyDietSummaryModel.fromJson(
        {'key': 'k', 'name': 'Egyptian', 'nameAr': nameAr, 'description': 'Local food', 'descriptionAr': aboutAr});
    (String, String) shown(ReadyDietSummaryModel d, bool ar) => (d.displayName(ar), d.displayDescription(ar));

    expect(shown(diet('أكل مصري', 'أكل البيت'), true), ('أكل مصري', 'أكل البيت'));
    expect(shown(diet('أكل مصري', 'أكل البيت'), false), ('Egyptian', 'Local food'));
    expect(shown(diet('', ''), true), ('Egyptian', 'Local food'));
  });
}
