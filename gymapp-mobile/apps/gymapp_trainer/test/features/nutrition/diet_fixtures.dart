import 'package:gymapp_core/gymapp_core.dart';

const rice =
    DietFoodOption(nameAr: 'رز مطبوخ', nameEn: 'Cooked rice', unit: 'g', per: 100, step: 50, usual: 150, calories: 130, protein: 2.7, carbs: 28);
const chicken = DietFoodOption(
    nameAr: 'فراخ مشوية', nameEn: 'Grilled chicken', unit: 'g', per: 100, step: 50, usual: 150, calories: 165, protein: 31, fat: 3.6);
const breaded =
    DietFoodOption(nameAr: 'فراخ بانيه', nameEn: 'Breaded chicken', unit: 'g', per: 100, step: 10, usual: 150, calories: 248, protein: 22);
const bread =
    DietFoodOption(nameAr: 'عيش بلدي', nameEn: 'Baladi bread', unit: 'pc', per: 1, step: 0.25, usual: 1, calories: 210, protein: 7, carbs: 43);

/// The same foods as the server sends them.
List<Map<String, dynamic>> foodsJson() => [
      for (final f in const [rice, chicken, bread])
        {
          'nameAr': f.nameAr, 'nameEn': f.nameEn, 'unit': f.unit, 'per': f.per, 'step': f.step, 'usual': f.usual,
          'calories': f.calories, 'protein': f.protein, 'carbs': f.carbs, 'fat': f.fat,
        },
    ];

Map<String, dynamic> mealJson(String type, String name, {double kcal = 400}) => {
      'mealType': type,
      'name': name,
      'description': 'EN $name',
      'foodItems': [
        {'name': 'فول مدمس (Ful medames)', 'quantity': 150.0, 'unit': 'g', 'calories': kcal},
      ],
      'totalCalories': kcal,
    };

const _macros = {'proteinGrams': 140.0, 'carbsGrams': 155.0, 'fatGrams': 45.0};

/// A client's plan as the server sends it: [days] by name; no macros when [macros] is 0.
Map<String, dynamic> planJson(Map<String, List<Map<String, dynamic>>> days, {double calories = 1600, int macros = 1}) => {
      'id': 'plan-1',
      'name': 'تخسيس بأكل مصري',
      'description': 'Fat loss',
      'dailyCalorieTarget': calories,
      'macroTargets': {for (final e in _macros.entries) e.key: e.value * macros},
      'days': [
        for (final e in days.entries) {'dayOfWeek': e.key, 'plannedMeals': e.value, 'alternatives': []},
      ],
    };

DietPlanModel planWith(Map<String, List<Map<String, dynamic>>> days, {double calories = 1600, int macros = 1}) =>
    DietPlanModel.fromJson(planJson(days, calories: calories, macros: macros));
