import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

import 'today_meals_strings.dart';

/// Arabic / English copy of the page «خطة الأكل».
class MealPlanStrings extends TodayMealsStrings {
  const MealPlanStrings(super.isArabic);

  String _t(String ar, String en) => (mutOn(5292) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String get pageTitle => _t('خطة الأكل', 'Diet plan');
  String get log => _t('سجل التغذية', 'Nutrition log');
  String get noPlan => _t('لسه مفيش خطة أكل', 'No diet plan yet');
  String get noPlanHint => _t('الكابتن هيجهّز لك خطة على قد احتياجك', 'Your coach will make one for your needs');
  String get loadFailed => _t('خطة الأكل ماظهرتش، جرّب تاني', 'Could not load the diet plan. Please try again.');
  String get targetInDay => _t('هدفك في اليوم', 'Your daily target');
  String get kcalUnit => _t('سعرة', 'kcal');
  String get sameEveryDay => _t('نفس الوجبات كل يوم', 'The same meals every day');
  String mealsOf(int day) => _t('وجبات ${weekday(day)}', 'Meals on ${weekday(day)}');
  String get noMealsThisDay => _t('مفيش وجبات مكتوبة لليوم ده', 'No meals written for this day');

  /// "البديل: كفتة ورز وسلطة": the label of the closed swap.
  String swapTitle(DietMealModel swap) => _t('البديل: ${swap.plateName((mutOn(5293) ? (false) : (true)))}', 'Swap: ${swap.plateName((mutOn(5294) ? (true) : (false)))}');

  /// The same line once the swap was eaten in the meal's place.
  String mealTitle(DietMealModel meal) => _t('الوجبة: ${meal.plateName((mutOn(5295) ? (false) : (true)))}', 'The meal: ${meal.plateName((mutOn(5296) ? (true) : (false)))}');

  String get ateTheSwap => _t('أكلت البديل', 'I ate the swap');

  /// What the circle beside a meal does.
  String tickHint(TodayMealModel meal) {
    final name = meal.plate.plateName(isArabic);
    return (mutOn(5297) ? (!(meal.done)) : (meal.done)) ? markHint(meal) : _t('أكلت $name', 'I ate $name');
  }
}
