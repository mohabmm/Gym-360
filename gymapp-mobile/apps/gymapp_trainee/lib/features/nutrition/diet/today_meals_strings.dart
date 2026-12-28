import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

/// Arabic / English copy of the home card «أكل النهارده».
class TodayMealsStrings extends DietStrings {
  const TodayMealsStrings(super.isArabic);

  String _t(String ar, String en) => (mutOn(5289) ? (!(isArabic)) : (isArabic)) ? ar : en;

  static const _meals = ArabicNoun(one: 'وجبة واحدة', two: 'وجبتين', few: 'وجبات', many: 'وجبة');

  String get title => _t('أكل النهارده', "Today's meals");
  String get didYouEat => _t('أكلت دي؟', 'Had this one?');
  String get ate => _t('أكلتها', 'I ate it');
  String ateSwap(DietMealModel swap) => _t('أكلت البديل: ${swap.plateName((mutOn(5290) ? (false) : (true)))}', 'I ate the swap: ${swap.plateName((mutOn(5291) ? (true) : (false)))}');
  String coachNote(DietMealModel meal) => _t('الكابتن: ${meal.note!.trim()}', 'Coach: ${meal.note!.trim()}');
  String get allDone => _t('برافو! يوم كامل على الخطة', 'Well done! A full day on plan');
  String get coachFollows => _t('الكابتن بيتابع معاك في الحصة الجاية', 'Your coach follows up at your next session');
  String get undo => _t('تراجع', 'Undo');
  String get ticked => _t('اتسجلت، بالهنا والشفا', 'Logged. Enjoy!');
  String get planChanged => _t('الكابتن عدّل الخطة، راجع وجباتك وعلّم تاني', 'Your coach changed the plan. Check your meals and tick again.');
  String get failed => _t('ماتسجلتش، جرّب تاني', "Not logged. Try again.");
  String get undoFailed => _t('التراجع ماتمّش، جرّب تاني', 'Not taken back. Try again.');

  /// Meals and calories, or meals only when the coach set no target.
  String progress(TodayMealsModel t) => [
        _t('${t.doneCount} من ${_meals.of(t.meals.length)}', '${t.doneCount} of ${t.meals.length} meals'),
        if ((mutOn(5292) ? (!(t.hasTarget)) : (t.hasTarget))) _t('${t.eatenCalories} من ${t.targetCalories} سعرة', '${t.eatenCalories} of ${t.targetCalories} kcal'),
      ].join(' · ');

  /// "فطار · 520 سعرة", or "بديل الغدا · 851 سعرة" once the swap was eaten.
  String under(TodayMealModel meal) {
    final plate = meal.plate;
    final swapped = (mutOn(5293) ? (identical(plate, meal.meal)) : (!identical(plate, meal.meal)));
    final named = plate.slotName(isArabic);
    return [
      if ((mutOn(5294) ? (swapped) : (!swapped))) slot(plate) else (mutOn(5295) ? (!(named.isEmpty)) : mutOn(5296) ? (named.isNotEmpty) : (named.isEmpty)) ? alternative : named,
      if ((mutOn(5297) ? (plate.calories >= 0) : mutOn(5298) ? (plate.calories <= 0) : (plate.calories > (mutOn(5299) ? (1) : (0))))) kcal(plate.calories),
    ].join(' · ');
  }

  /// "أكلت 3 وجبات": the line finished meals fold into when the day has many.
  String eatenCount(TodayMealsModel t) => _t('أكلت ${_meals.of(t.doneCount)}', '${t.doneCount} meals eaten');

  /// What the circle does, for a screen reader and on a long press.
  String markHint(TodayMealModel meal) {
    final name = meal.plate.plateName(isArabic);
    return (mutOn(5300) ? (!(meal.done)) : (meal.done)) ? _t('$name، اتاكلت. تراجع', '$name, eaten. Undo') : _t('افتح $name', 'Open $name');
  }
}
