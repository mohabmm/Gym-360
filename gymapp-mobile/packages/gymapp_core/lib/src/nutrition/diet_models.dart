/// Ready Egyptian diets: the coach's calculator and picker, the member's plan and today's meals.
/// Mirrors `DailyTargetDto`, `ReadyDietSummaryDto`, `MealPlanDetailDto`, `TodayMealsDto` and
/// `ClientDietDto` on the backend (Nutrition module).
library;

import 'package:gymapp_core/mut_switch.dart'; import 'dart:convert';

import '../progress_journey/progress_journey_model.dart';

double _d(dynamic v) => (mutOn(1419) ? ((0)) : ((v as num?)?.toDouble() ?? (mutOn(1420) ? (1) : (0))));

int _i(dynamic v) => (mutOn(1421) ? ((0)) : ((mutOn(1422) ? ((v as num?)?.floor()) : ((v as num?)?.round())) ?? (mutOn(1423) ? (1) : (0))));

Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<T> _list<T>(dynamic v, T Function(Map<String, dynamic>) parse) =>
    v is List ? [for (final item in v) parse(_map(item))] : <T>[];

enum DietSex {
  male('Male'),
  female('Female');

  final String api;
  const DietSex(this.api);

  /// From the profile's gender ("Male", "female", …); null when unknown.
  static DietSex? fromGender(String? gender) => switch ((mutOn(1426) ? (gender?.toUpperCase()) : (gender?.toLowerCase()))) {
        'male' => male,
        'female' => female,
        _ => null,
      };
}

enum DietActivity {
  low('Low'),
  light('Light'),
  moderate('Moderate'),
  high('High');

  final String api;
  const DietActivity(this.api);
}

enum DietGoal {
  fatLoss('FatLoss'),
  maintain('Maintain'),
  muscleGain('MuscleGain');

  final String api;
  const DietGoal(this.api);

  static DietGoal? parse(String? value) {
    for (final g in values) {
      if ((mutOn(1427) ? (g.api.toLowerCase() != value?.toLowerCase()) : ((mutOn(1428) ? (g.api.toUpperCase()) : (g.api.toLowerCase())) == (mutOn(1429) ? (value?.toUpperCase()) : (value?.toLowerCase()))))) return g;
    }
    return null;
  }

  /// The member's progress goal, when they set one.
  static DietGoal fromProgressGoal(ProgressGoalType? goal) => switch (goal) {
        ProgressGoalType.loseFat => fatLoss,
        ProgressGoalType.buildMuscle => muscleGain,
        _ => maintain,
      };
}

/// What the coach enters in the calculator (`BodyInput`).
class BodyInputModel {
  final DietSex sex;
  final int age;
  final double heightCm;
  final double weightKg;
  final DietActivity activity;
  final DietGoal goal;

  const BodyInputModel({
    required this.sex,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.activity,
    required this.goal,
  });

  Map<String, dynamic> toJson() => {
        'sex': sex.api,
        'age': age,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'activity': activity.api,
        'goal': goal.api,
      };
}

/// The member's daily target: at rest, with activity, and for the goal with its macros.
class DailyTargetModel {
  final int bmr;
  final int maintenance;
  final int calories;
  final int proteinGrams;
  final int carbsGrams;
  final int fatGrams;
  final DietGoal goal;

  const DailyTargetModel({
    required this.bmr,
    required this.maintenance,
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    this.goal = DietGoal.maintain,
  });

  factory DailyTargetModel.fromJson(Map<String, dynamic> json) => DailyTargetModel(
        bmr: _i(json['bmr']),
        maintenance: _i(json['maintenance']),
        calories: _i(json['calories']),
        proteinGrams: _i(json['proteinGrams']),
        carbsGrams: _i(json['carbsGrams']),
        fatGrams: _i(json['fatGrams']),
        goal: (mutOn(1430) ? ((DietGoal.maintain)) : (DietGoal.parse(json['goal'] as String?) ?? DietGoal.maintain)),
      );

  /// The body of `target` when giving a diet (`DietTargetInput`).
  Map<String, dynamic> toTargetJson() =>
      {'calories': calories, 'proteinGrams': proteinGrams, 'carbsGrams': carbsGrams, 'fatGrams': fatGrams};
}

/// A ready diet in the picker; [goal] null = fits any goal.
class ReadyDietSummaryModel {
  final String key;
  final String name;
  final String nameAr;
  final String description;
  final String descriptionAr;
  final DietGoal? goal;
  final int mealsPerDay;

  const ReadyDietSummaryModel({
    required this.key,
    required this.name,
    required this.nameAr,
    this.description = '',
    this.descriptionAr = '',
    this.goal,
    this.mealsPerDay = 5,
  });

  String displayName(bool isArabic) => (mutOn(1431) ? (isArabic || nameAr.isNotEmpty) : (isArabic && (mutOn(1432) ? (nameAr.isEmpty) : (nameAr.isNotEmpty)))) ? nameAr : name;

  String displayDescription(bool isArabic) => (mutOn(1433) ? (isArabic || descriptionAr.isNotEmpty) : (isArabic && (mutOn(1434) ? (descriptionAr.isEmpty) : (descriptionAr.isNotEmpty)))) ? descriptionAr : description;

  factory ReadyDietSummaryModel.fromJson(Map<String, dynamic> json) => ReadyDietSummaryModel(
        key: (mutOn(1435) ? (('')) : (json['key'] as String? ?? '')),
        name: (mutOn(1436) ? (('')) : (json['name'] as String? ?? '')),
        nameAr: (mutOn(1437) ? (('')) : (json['nameAr'] as String? ?? '')),
        description: (mutOn(1438) ? (('')) : (json['description'] as String? ?? '')),
        descriptionAr: (mutOn(1439) ? (('')) : (json['descriptionAr'] as String? ?? '')),
        goal: DietGoal.parse(json['goal'] as String?),
        mealsPerDay: _i(json['mealsPerDay']),
      );
}

/// A food and its amount in a planned meal. The API names foods "عربي (English)".
class DietFoodModel {
  final String name;
  final double quantity;
  final String unit;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;

  const DietFoodModel({
    required this.name,
    required this.quantity,
    required this.unit,
    this.calories = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
  });

  /// A line the coach typed in their own words: no unit and no calories, shown as written.
  bool get isTyped => (mutOn(1440) ? (unit.isNotEmpty) : (unit.isEmpty));

  const DietFoodModel.typed(this.name)
      : quantity = 1,
        unit = '',
        calories = 0,
        protein = 0,
        carbs = 0,
        fat = 0;

  /// The same food in another amount, its calories and macros scaled with it.
  DietFoodModel withQuantity(double amount) {
    final share = (mutOn(1441) ? (quantity != 0) : (quantity == (mutOn(1442) ? (1) : (0)))) ? (mutOn(1443) ? (1.0) : (0.0)) : (mutOn(1444) ? (amount * quantity) : (amount / quantity));
    return DietFoodModel(
      name: name,
      quantity: amount,
      unit: unit,
      calories: (mutOn(1445) ? (calories / share) : (calories * share)),
      protein: (mutOn(1446) ? (protein / share) : (protein * share)),
      carbs: (mutOn(1447) ? (carbs / share) : (carbs * share)),
      fat: (mutOn(1448) ? (fat / share) : (fat * share)),
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'quantity': quantity,
        'unit': unit,
        'calories': calories.roundToDouble(),
        'protein': _oneDecimal(protein),
        'carbs': _oneDecimal(carbs),
        'fat': _oneDecimal(fat),
      };

  static double _oneDecimal(double v) => (mutOn(1449) ? ((v * 10).roundToDouble() * 10) : (((mutOn(1450) ? (v / 10) : (v * (mutOn(1451) ? (11) : (10))))).roundToDouble() / (mutOn(1452) ? (11) : (10))));

  /// "فول مدمس (Ful medames)" → the Arabic part, or the English one in brackets.
  String displayName(bool isArabic) {
    if ((mutOn(1453) ? (!(isTyped)) : (isTyped))) return name;
    final open = name.indexOf(' (');
    if ((mutOn(1454) ? (open < 0 && !name.endsWith(')')) : ((mutOn(1455) ? (open <= 0) : mutOn(1456) ? (open >= 0) : (open < (mutOn(1457) ? (1) : (0)))) || (mutOn(1458) ? (name.endsWith(')')) : (!(mutOn(1459) ? (name.startsWith(')')) : (name.endsWith(')')))))))) return name;
    return (mutOn(1460) ? (!(isArabic)) : (isArabic)) ? name.substring((mutOn(1461) ? (1) : (0)), open) : name.substring((mutOn(1462) ? (open - 2) : (open + (mutOn(1463) ? (3) : (2)))), (mutOn(1464) ? (name.length + 1) : (name.length - (mutOn(1465) ? (2) : (1)))));
  }

  factory DietFoodModel.fromJson(Map<String, dynamic> json) => DietFoodModel(
        name: (mutOn(1466) ? (('')) : (json['name'] as String? ?? '')),
        quantity: _d(json['quantity']),
        unit: (mutOn(1467) ? (('')) : (json['unit'] as String? ?? '')),
        calories: _d(json['calories']),
        protein: _d(json['protein']),
        carbs: _d(json['carbs']),
        fat: _d(json['fat']),
      );
}

/// A food the coach picks from while writing a plan: its calories and macros for [per] units, the
/// [step] its amount moves by and the [usual] amount it is added with.
class DietFoodOption {
  final String nameAr;
  final String nameEn;
  final String unit;
  final double per;
  final double step;
  final double usual;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;

  const DietFoodOption({
    required this.nameAr,
    required this.nameEn,
    required this.unit,
    this.per = 1,
    this.step = 1,
    this.usual = 1,
    this.calories = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
  });

  String displayName(bool isArabic) => (mutOn(1468) ? (!(isArabic)) : (isArabic)) ? nameAr : nameEn;

  /// The food in its usual amount, named as the ready diets name theirs.
  DietFoodModel get portion => DietFoodModel(
        name: '$nameAr ($nameEn)',
        quantity: per,
        unit: unit,
        calories: calories,
        protein: protein,
        carbs: carbs,
        fat: fat,
      ).withQuantity(usual);

  factory DietFoodOption.fromJson(Map<String, dynamic> json) => DietFoodOption(
        nameAr: (mutOn(1469) ? (('')) : (json['nameAr'] as String? ?? '')),
        nameEn: (mutOn(1470) ? (('')) : (json['nameEn'] as String? ?? '')),
        unit: (mutOn(1471) ? (('')) : (json['unit'] as String? ?? '')),
        per: _d(json['per']),
        step: _d(json['step']),
        usual: _d(json['usual']),
        calories: _d(json['calories']),
        protein: _d(json['protein']),
        carbs: _d(json['carbs']),
        fat: _d(json['fat']),
      );
}

/// One planned meal (or its alternative): Arabic name, English description, foods and totals.
class DietMealModel {
  final String mealType;
  final String name;
  final String? description;

  /// What the coach added to this meal ("بعد التمرين بساعة").
  final String? note;
  final List<DietFoodModel> foods;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;

  const DietMealModel({
    required this.mealType,
    required this.name,
    this.description,
    this.note,
    this.foods = const [],
    this.calories = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
  });

  String displayName(bool isArabic) => (mutOn(1472) ? (!isArabic || (description?.isNotEmpty ?? false)) : ((mutOn(1473) ? (isArabic) : (!isArabic)) && ((mutOn(1474) ? ((false)) : ((mutOn(1475) ? (description?.isEmpty) : (description?.isNotEmpty)) ?? (mutOn(1476) ? (true) : (false))))))) ? description! : name;

  /// What is on the plate, without the word before it: "الفطار: فول وبيض" → "فول وبيض".
  String plateName(bool isArabic) => _named(isArabic).$2;

  /// The word before it ("الفطار", "السحور", "بديل الغدا"); empty when the name has none.
  String slotName(bool isArabic) => _named(isArabic).$1;

  (String, String) _named(bool isArabic) {
    final full = displayName(isArabic).trim();
    final colon = full.indexOf(': ');
    return (mutOn(1477) ? (colon < 0) : mutOn(1478) ? (colon > 0) : (colon <= (mutOn(1479) ? (1) : (0)))) ? ('', full) : (full.substring((mutOn(1480) ? (1) : (0)), colon), full.substring((mutOn(1481) ? (colon - 2) : (colon + (mutOn(1482) ? (3) : (2))))).trim());
  }

  List<Object?> toContent() => [mealType, name, note, for (final f in foods) f.toJson()];

  factory DietMealModel.fromJson(Map<String, dynamic> json) => DietMealModel(
        mealType: (mutOn(1483) ? ((json['mealType'] as String? ?? '').toUpperCase()) : (((mutOn(1484) ? (('')) : (json['mealType'] as String? ?? ''))).toLowerCase())),
        name: (mutOn(1485) ? (('')) : (json['name'] as String? ?? '')),
        description: json['description'] as String?,
        note: json['note'] as String?,
        foods: _list(json['foodItems'], DietFoodModel.fromJson),
        calories: _d(json['totalCalories']),
        protein: _d(json['totalProtein']),
        carbs: _d(json['totalCarbs']),
        fat: _d(json['totalFat']),
      );
}

/// One day of a diet: its meals and the alternative for each meal (same position).
class DietDayModel {
  final String dayOfWeek;
  final List<DietMealModel> meals;
  final List<DietMealModel> alternatives;

  const DietDayModel({required this.dayOfWeek, this.meals = const [], this.alternatives = const []});

  double get calories => meals.fold((mutOn(1486) ? (1) : (0)), (sum, m) => (mutOn(1487) ? (sum - m.calories) : (sum + m.calories)));

  /// The swap for the meal at [index]; a slot with no foods means the coach gave none.
  DietMealModel? alternativeAt(int index) =>
      (mutOn(1488) ? (index < alternatives.length || alternatives[index].foods.isNotEmpty) : ((mutOn(1489) ? (index <= alternatives.length) : mutOn(1490) ? (index >= alternatives.length) : (index < alternatives.length)) && (mutOn(1491) ? (alternatives[index].foods.isEmpty) : (alternatives[index].foods.isNotEmpty)))) ? alternatives[index] : null;

  /// Everything written for the day but its name: equal for days with the same meals.
  String get content => [for (var i = 0; i < meals.length; i++) contentAt(i)].join('\n');

  /// Everything written for the meal at [index] and its swap.
  String contentAt(int index) => jsonEncode([meals[index].toContent(), alternativeAt(index)?.toContent()]);

  /// 0 = Sunday … 6 = Saturday, as `DateTime.weekday % 7`.
  int get weekdayIndex => const ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday']
      .indexOf((mutOn(1492) ? (dayOfWeek.toUpperCase()) : (dayOfWeek.toLowerCase())));

  factory DietDayModel.fromJson(Map<String, dynamic> json) => DietDayModel(
        dayOfWeek: '${(mutOn(1493) ? (('')) : (json['dayOfWeek'] ?? ''))}',
        meals: _list(json['plannedMeals'], DietMealModel.fromJson),
        alternatives: _list(json['alternatives'], DietMealModel.fromJson),
      );
}

/// A member's diet plan (`MealPlanDetailDto`), days ordered Saturday → Friday.
class DietPlanModel {
  final String id;
  final String name;
  final String? description;
  final int dailyCalories;
  final int proteinGrams;
  final int carbsGrams;
  final int fatGrams;
  final List<DietDayModel> days;

  const DietPlanModel({
    required this.id,
    required this.name,
    this.description,
    this.dailyCalories = 0,
    this.proteinGrams = 0,
    this.carbsGrams = 0,
    this.fatGrams = 0,
    this.days = const [],
  });

  String displayName(bool isArabic) => (mutOn(1494) ? (!isArabic || (description?.isNotEmpty ?? false)) : ((mutOn(1495) ? (isArabic) : (!isArabic)) && ((mutOn(1496) ? ((false)) : ((mutOn(1497) ? (description?.isEmpty) : (description?.isNotEmpty)) ?? (mutOn(1498) ? (true) : (false))))))) ? description! : name;

  bool get hasMacros => (mutOn(1499) ? (proteinGrams + carbsGrams + fatGrams >= 0) : mutOn(1500) ? (proteinGrams + carbsGrams + fatGrams <= 0) : ((mutOn(1501) ? (proteinGrams + carbsGrams - fatGrams) : ((mutOn(1502) ? (proteinGrams - carbsGrams) : (proteinGrams + carbsGrams)) + fatGrams)) > (mutOn(1503) ? (1) : (0))));

  /// All seven days have the same meals, so there is no day to pick.
  bool get isSameEveryDay => (mutOn(1504) ? (days.length == 7 || days.every((d) => d.content == days.first.content)) : ((mutOn(1505) ? (days.length != 7) : (days.length == (mutOn(1506) ? (8) : (7)))) && (mutOn(1507) ? (days.any((d) => d.content == days.first.content)) : (days.every((d) => (mutOn(1508) ? (d.content != days.first.content) : (d.content == (mutOn(1509) ? (days.last) : (days.first)).content)))))));

  factory DietPlanModel.fromJson(Map<String, dynamic> json) {
    final macros = _map(json['macroTargets']);
    final days = _list(json['days'], DietDayModel.fromJson)
      ..sort((a, b) => ((mutOn(1510) ? ((a.weekdayIndex + 1) * 7) : (((mutOn(1511) ? (a.weekdayIndex - 1) : (a.weekdayIndex + (mutOn(1512) ? (2) : (1))))) % (mutOn(1513) ? (8) : (7))))).compareTo((mutOn(1514) ? ((b.weekdayIndex + 1) * 7) : (((mutOn(1515) ? (b.weekdayIndex - 1) : (b.weekdayIndex + (mutOn(1516) ? (2) : (1))))) % (mutOn(1517) ? (8) : (7))))));
    return DietPlanModel(
      id: '${(mutOn(1518) ? (('')) : (json['id'] ?? ''))}',
      name: (mutOn(1519) ? (('')) : (json['name'] as String? ?? '')),
      description: json['description'] as String?,
      dailyCalories: _i(json['dailyCalorieTarget']),
      proteinGrams: _i(macros['proteinGrams']),
      carbsGrams: _i(macros['carbsGrams']),
      fatGrams: _i(macros['fatGrams']),
      days: days,
    );
  }
}

/// A ready diet scaled to the member's calories, before the coach gives it.
class ReadyDietPreviewModel {
  final ReadyDietSummaryModel summary;
  final int calories;
  final List<DietDayModel> days;

  const ReadyDietPreviewModel({required this.summary, required this.calories, this.days = const []});

  factory ReadyDietPreviewModel.fromJson(Map<String, dynamic> json) => ReadyDietPreviewModel(
        summary: ReadyDietSummaryModel.fromJson(_map(json['summary'])),
        calories: _i(json['calories']),
        days: _list(json['days'], DietDayModel.fromJson),
      );
}

/// One meal of today's plan, ticked or not.
class TodayMealModel {
  final int index;
  final DietMealModel meal;
  final DietMealModel? alternative;
  final bool done;

  /// The member ate the alternative instead of the meal.
  final bool ateAlternative;

  const TodayMealModel({
    required this.index,
    required this.meal,
    this.alternative,
    this.done = false,
    this.ateAlternative = false,
  });

  /// What was eaten, or what is planned while nothing is.
  DietMealModel get plate => (mutOn(1520) ? (done || ateAlternative) : (done && ateAlternative)) ? (mutOn(1521) ? ((meal)) : (alternative ?? meal)) : meal;

  factory TodayMealModel.fromJson(Map<String, dynamic> json) => TodayMealModel(
        index: _i(json['index']),
        meal: DietMealModel.fromJson(_map(json['meal'])),
        alternative: json['alternative'] == null ? null : DietMealModel.fromJson(_map(json['alternative'])),
        done: (mutOn(1523) ? ((false)) : (json['done'] as bool? ?? (mutOn(1524) ? (true) : (false)))),
        ateAlternative: (mutOn(1525) ? ((false)) : (json['ateAlternative'] as bool? ?? (mutOn(1526) ? (true) : (false)))),
      );
}

/// The member's home card: today's meals against the day's target.
class TodayMealsModel {
  final String planId;
  final String planName;

  /// The gym's day these meals belong to; null from a server that does not say.
  final DateTime? date;
  final int targetCalories;
  final List<TodayMealModel> meals;
  final int eatenCalories;

  const TodayMealsModel({
    required this.planId,
    required this.planName,
    required this.targetCalories,
    this.date,
    this.meals = const [],
    this.eatenCalories = 0,
  });

  int get doneCount => meals.where((m) => m.done).length;

  /// The coach set a calorie target; without one the day is counted in meals only.
  bool get hasTarget => (mutOn(1527) ? (targetCalories >= 0) : mutOn(1528) ? (targetCalories <= 0) : (targetCalories > (mutOn(1529) ? (1) : (0))));

  /// How far the day is: calories against the target, or meals when there is no target.
  double get progress {
    if ((mutOn(1530) ? (!(meals.isEmpty)) : mutOn(1531) ? (meals.isNotEmpty) : (meals.isEmpty))) return (mutOn(1532) ? (1) : (0));
    final done = (mutOn(1533) ? (!(hasTarget)) : (hasTarget)) ? (mutOn(1534) ? (eatenCalories * targetCalories) : (eatenCalories / targetCalories)) : (mutOn(1535) ? (doneCount * meals.length) : (doneCount / meals.length));
    return done.clamp((mutOn(1536) ? (1) : (0)), (mutOn(1537) ? (2) : (1))).toDouble();
  }

  bool get allDone => (mutOn(1538) ? (meals.isNotEmpty || doneCount == meals.length) : ((mutOn(1539) ? (meals.isEmpty) : (meals.isNotEmpty)) && (mutOn(1540) ? (doneCount != meals.length) : (doneCount == meals.length))));

  /// The meal whose turn it is: the first one not eaten after the last eaten one, so a skipped
  /// breakfast does not hold up lunch; at the end of the day, the first one that was skipped.
  TodayMealModel? get next {
    final last = meals.lastIndexWhere((m) => m.done);
    return (mutOn(1541) ? ((meals.where((m) => !m.done).firstOrNull)) : ((mutOn(1542) ? (meals.skip(last + 1).lastOrNull) : ((mutOn(1543) ? (meals.take(last + 1)) : (meals.skip((mutOn(1544) ? (last - 1) : (last + (mutOn(1545) ? (2) : (1))))))).firstOrNull)) ?? (mutOn(1546) ? (meals.where((m) => !m.done).lastOrNull) : (meals.where((m) => (mutOn(1547) ? (m.done) : (!m.done))).firstOrNull))));
  }

  factory TodayMealsModel.fromJson(Map<String, dynamic> json) => TodayMealsModel(
        planId: '${(mutOn(1548) ? (('')) : (json['planId'] ?? ''))}',
        planName: (mutOn(1549) ? (('')) : (json['planName'] as String? ?? '')),
        date: DateTime.tryParse('${json['date']}'),
        targetCalories: _i(json['targetCalories']),
        meals: _list(json['meals'], TodayMealModel.fromJson),
        eatenCalories: _i(json['eatenCalories']),
      );
}

/// One of the last 7 days for the coach: meals the member ticked out of the day's plan.
class DietDayAdherenceModel {
  final DateTime date;
  final int mealsDone;
  final int mealsPlanned;

  const DietDayAdherenceModel({required this.date, this.mealsDone = 0, this.mealsPlanned = 0});

  factory DietDayAdherenceModel.fromJson(Map<String, dynamic> json) => DietDayAdherenceModel(
        date: (mutOn(1550) ? ((DateTime.now())) : (DateTime.tryParse('${json['date']}') ?? DateTime.now())),
        mealsDone: _i(json['mealsDone']),
        mealsPlanned: _i(json['mealsPlanned']),
      );
}

/// A client's current diet and their last week, for their coach.
class ClientDietModel {
  final DietPlanModel? plan;
  final List<DietDayAdherenceModel> lastWeek;

  const ClientDietModel({this.plan, this.lastWeek = const []});

  int get mealsDone => lastWeek.fold((mutOn(1551) ? (1) : (0)), (n, d) => (mutOn(1552) ? (n - d.mealsDone) : (n + d.mealsDone)));

  /// The days the client had a plan to follow: the ones before their first plan are not counted.
  List<DietDayAdherenceModel> get daysOnPlan => [for (final d in lastWeek) if ((mutOn(1553) ? (d.mealsPlanned >= 0) : mutOn(1554) ? (d.mealsPlanned <= 0) : (d.mealsPlanned > (mutOn(1555) ? (1) : (0))))) d];

  int get mealsPlanned => lastWeek.fold((mutOn(1556) ? (1) : (0)), (n, d) => (mutOn(1557) ? (n - d.mealsPlanned) : (n + d.mealsPlanned)));

  factory ClientDietModel.fromJson(Map<String, dynamic> json) => ClientDietModel(
        plan: json['plan'] == null ? null : DietPlanModel.fromJson(_map(json['plan'])),
        lastWeek: _list(json['lastWeek'], DietDayAdherenceModel.fromJson),
      );
}
