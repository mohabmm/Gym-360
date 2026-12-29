import 'dart:io';

import 'package:gymapp_core/gymapp_core.dart';

import 'test_api_client.dart';

/// A meal as the server sends it, with one food in grams and a loaf.
Map<String, dynamic> dietMeal(String type, String name, double kcal, {String? note}) => {
      'mealType': type,
      'name': name,
      'description': 'EN $name',
      'note': note,
      'foodItems': [
        {'name': 'فول مدمس (Ful medames)', 'quantity': 150.0, 'unit': 'g', 'calories': kcal},
        {'name': 'عيش بلدي (Baladi bread (loaf))', 'quantity': 0.5, 'unit': 'pc', 'calories': 105.0},
      ],
      'totalCalories': kcal,
    };

/// The member's day on a server that keeps the ticks: what is posted is what the next load shows.
class DietDay {
  final List<Map<String, dynamic>> meals;
  final double target;
  final TestApiClient api = buildTestApiClient();

  /// The coach changed the plan: the server refuses the tap.
  bool planChanged = false;

  /// The plan these meals are of.
  String planId = 'diet-1';

  /// The server answers nothing: ticks, undos and loads fail.
  bool isDown = false;

  /// The server keeps the tick, and the connection drops before its answer arrives.
  bool losesAnswers = false;

  DietDay(List<(Map<String, dynamic>, Map<String, dynamic>?)> plates, {this.target = 1800, Set<int> eaten = const {}})
      : meals = [
          for (final (i, (meal, swap)) in plates.indexed)
            {'index': i, 'meal': meal, 'alternative': swap, 'done': eaten.contains(i), 'ateAlternative': false},
        ] {
    api.adapter.onGet(ApiEndpoints.myMealsToday, respond: (_) => isDown ? api.adapter.error(500) : api.adapter.ok(today()));
    for (var i = 0; i < meals.length; i++) {
      api.adapter.onPost(ApiEndpoints.myMealDone(i), respond: (r) {
        if (planChanged || isDown) return api.adapter.error(isDown ? 500 : 409);
        meals[i]
          ..['done'] = true
          ..['ateAlternative'] = r.bodyAsMap?['alternative'];
        if (losesAnswers) throw const SocketException('connection lost');
        return api.adapter.ok(today());
      });
      api.adapter.onDelete(ApiEndpoints.myMealDone(i), respond: (_) {
        if (isDown) return api.adapter.error(500);
        meals[i]['done'] = false;
        return api.adapter.ok(today());
      });
    }
  }

  /// Breakfast, lunch with a swap and a note, dinner.
  factory DietDay.three({double target = 1800, Set<int> eaten = const {}}) => DietDay([
        (dietMeal('Breakfast', 'الفطار: فول وبيض', 520), null),
        (
          dietMeal('Lunch', 'الغدا: فراخ ورز وسلطة', 850, note: 'ابدأ بالسلطة قبل الرز'),
          dietMeal('Lunch', 'بديل الغدا: كفتة ورز وسلطة', 851),
        ),
        (dietMeal('Dinner', 'العشا: بيض وعيش وسلطة', 430), null),
      ], target: target, eaten: eaten);

  /// A ready diet's day: five meals.
  factory DietDay.five({Set<int> eaten = const {}}) => DietDay([
        (dietMeal('Breakfast', 'الفطار: فول وبيض', 420), null),
        (dietMeal('Snack', 'سناك: زبادي وبرتقال', 230), null),
        (dietMeal('Lunch', 'الغدا: فراخ ورز وسلطة', 650), null),
        (dietMeal('Snack', 'سناك: لوز', 115), null),
        (dietMeal('Dinner', 'العشا: جبنة قريش وخيار', 320), null),
      ], eaten: eaten);

  double get _eatenCalories => meals.where((m) => m['done'] == true).fold(0, (sum, m) {
        final plate = (m['ateAlternative'] == true ? m['alternative'] : m['meal']) as Map;
        return sum + (plate['totalCalories'] as double);
      });

  /// The day as the server sends it now.
  Map<String, dynamic> today() => {
        'planId': planId,
        'planName': 'تخسيس بأكل مصري',
        'targetCalories': target,
        'eatenCalories': _eatenCalories,
        'meals': meals,
      };

  static const _week = ['saturday', 'sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday'];

  /// The plan these meals come from: the same every day, or only on [onDays].
  Map<String, dynamic> plan({List<String> onDays = _week, String id = 'diet-1'}) => {
        'id': id,
        'name': 'تخسيس بأكل مصري',
        'description': 'Fat loss on Egyptian food',
        'dailyCalorieTarget': target,
        'macroTargets': {'proteinGrams': 140.0, 'carbsGrams': 180.0, 'fatGrams': 58.0},
        'days': [
          for (final day in onDays)
            {
              'dayOfWeek': day,
              'plannedMeals': [for (final m in meals) m['meal']],
              'alternatives': [for (final m in meals) m['alternative'] ?? (dietMeal('Snack', '', 0)..remove('foodItems'))],
            },
        ],
      };

  List<String> get sent => [
        for (final r in api.adapter.recorded)
          if (r.method != 'GET') '${r.method} ${r.path}',
      ];
}
