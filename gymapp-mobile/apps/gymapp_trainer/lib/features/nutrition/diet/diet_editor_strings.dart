import 'package:gymapp_core/gymapp_core.dart';

import 'diet_draft.dart';
import 'trainer_diet_strings.dart';

/// Arabic / English copy for writing and changing a client's diet.
class DietEditorStrings extends TrainerDietStrings {
  const DietEditorStrings(super.isArabic);

  /// What is said about one day of the week.
  DietDayStrings on(int day) => DietDayStrings(this, weekday(day));

  // Ready or written.
  String get startTitle => t('هتبدأ منين؟', 'Where do you start?');
  String get startReady => t('نظام جاهز على قد سعراته', 'A ready diet sized for them');
  String get startReadyHint => t('بنحسب سعراته وبتختار نظام أكل مصري، وتقدر تعدّل فيه', 'We work out their calories, you pick a diet and can change it');
  String get startWritten => t('أكتبها بنفسي', 'Write it myself');
  String get startWrittenHint => t('وجبة وجبة، من القايمة أو بكلامك', 'Meal by meal, from the list or in your words');
  String get editFirst => t('عدّل الوجبات الأول', 'Change the meals first');
  String get editDiet => t('عدّل الخطة', 'Edit the plan');

  // The editor.
  String get writeTitle => t('اكتب خطة الأكل', 'Write the diet');
  String get newPlanName => t('خطة أكل مخصوصة', 'Personal diet plan');
  String get planName => t('اسم الخطة', 'Plan name');
  String get targetField => t('هدف السعرات في اليوم (اختياري)', 'Daily calories target (optional)');
  String targetFromMeals(DailyTargetModel own) => t(
      'لو سبتها فاضية هنحط مجموع الوجبات: ${own.calories}', "Left empty, we use the meals' total: ${own.calories}");
  String get targetRange => t('من 1000 لـ 5000 سعرة', '1000 to 5000 kcal');
  String get everyDayMeals => t('وجبات كل يوم', 'Meals, every day');
  String get noMeals => t('ابدأ بأول وجبة', 'Start with the first meal');
  String get noMealsThisDay => t('مفيش وجبات في اليوم ده', 'No meals on this day');
  String get removeMeal => t('شيل الوجبة', 'Remove the meal');
  String editAllDays(Set<int> on) => t('عدّلها في كل أيامها (${days(on)})', 'Change on all its days (${days(on)})');
  String get editOneDay => t('عدّلها في يوم واحد بس', 'Change on one day only');
  String get whichDay => t('أنهي يوم؟', 'Which day?');
  String get removeAllDays => t('شيلها من كل أيامها', 'Remove from all its days');
  String get mealRemoved => t('الوجبة اتشالت', 'Meal removed');
  String get undo => t('تراجع', 'Undo');
  String get send => t('ابعت الخطة للعميل', 'Send the plan to the client');
  String get saveEdit => t('احفظ التعديل', 'Save the changes');
  String get sent => t('الخطة وصلت للعميل ✅', 'The client has the plan ✅');
  String get edited => t('التعديل وصل للعميل ✅', 'The client has the changes ✅');
  String get incomplete => t('اكتب اسم الخطة ووجبة واحدة على الأقل', 'Give the plan a name and at least one meal');
  String get discardTitle => t('تخرج من غير حفظ؟', 'Leave without saving?');
  String get discardBody => t('اللي كتبته هيضيع.', 'What you wrote will be lost.');
  String get discard => t('اخرج', 'Leave');
  String get keepWriting => t('كمّل كتابة', 'Keep writing');

  // One meal.
  String get close => t('اقفل', 'Close');
  String get foodSearch => t('دوّر على أكلة أو اكتبها بكلامك', 'Find a food or type it in your words');
  String addTyped(String text) => t('ضيف «$text» زي ما هي', 'Add "$text" as typed');
  String get pickOrAdd => t('اختار من اللي تحت، أو ضيفها زي ما هي', 'Pick one below, or add it as typed');
  String get typedHint => t('من غير سعرات', 'No calories');
  String get swapSection => t('بديل للوجبة (اختياري)', 'Swap for the meal (optional)');
  String get noteField => t('ملاحظة (اختياري)', 'Note (optional)');
  String get noteHint => t('مثلاً: بعد التمرين بساعة', 'e.g. an hour after training');
  String get daysSection => t('الأيام', 'Days');
  String get everyDay => t('كل يوم', 'Every day');

  /// "كل يوم", "كل يوم ما عدا الجمعة", or the days by name.
  String days(Set<int> days) {
    String names(bool Function(int day) wanted) =>
        [for (final d in weekFromSaturday) if (wanted(d)) weekday(d)].join(t('، ', ', '));
    final off = names((d) => !days.contains(d));
    return switch (days.length) {
      7 => everyDay,
      6 => t('كل يوم ما عدا $off', 'Every day except $off'),
      _ => names(days.contains),
    };
  }

  String get done => t('تمام', 'Done');
  String get less => t('أقل', 'Less');
  String get more => t('أكتر', 'More');
  String get remove => t('شيل', 'Remove');
  String amountOf(DietFoodModel f) => t('كمية ${f.displayName(isArabic)}', 'Amount of ${f.displayName(isArabic)}');
  String unitOf(DietFoodModel f) => switch (f.unit) {
        'g' => t('جم', 'g'),
        'ml' => t('مل', 'ml'),
        _ => t('عدد', 'pcs'),
      };

  /// "443 سعرة · بروتين 45 جم": the two numbers a coach looks at.
  String energy(DietEnergy e) => [
        if (e.calories > 0) kcal(e.calories),
        if (e.protein >= 1) '$protein ${grams(e.protein)}',
      ].join(' · ');

  // The client's tab.
  String get planMeals => t('وجبات الخطة', 'The plan\'s meals');
}

/// The copy that names a day of the week.
class DietDayStrings {
  final DietEditorStrings _s;
  final String _day;

  const DietDayStrings(this._s, this._day);

  String get meals => _s.t('وجبات $_day', 'Meals on $_day');
  String get edit => _s.t('عدّلها في $_day بس', 'Change on $_day only');
  String get remove => _s.t('شيلها من $_day بس', 'Remove from $_day only');
}
