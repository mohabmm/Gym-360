import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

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

  String get startTemplate => t('قالب من قوالبي', 'One of my templates');
  String get startTemplateHint => t('ابعته زي ما هو، أو ظبط سعراته للعميل', 'Give it as it is, or size it for the client');
  String get templatesFailed => t('قوالبك ماحمّلتش. دوس عشان تجرّب تاني.', "Your templates didn't load. Tap to try again.");
  String nowFollows(DietPlanModel p) => t('الخطة الحالية: «${p.displayName((mutOn(9192) ? (false) : (true)))}». الجديدة هتاخد مكانها.',
      'Now on "${p.displayName((mutOn(9193) ? (true) : (false)))}". The new one takes its place.');

  // A template of the coach's own.
  String get newTemplate => t('قالب خطة أكل', 'Diet template');
  String get editTemplate => t('عدّل القالب', 'Edit the template');
  String get saveTemplate => t('احفظ القالب', 'Save the template');
  String get templateSaved => t('القالب اتحفظ ✅', 'Template saved ✅');
  String get templateNameHelp => t('العميل هيشوف الاسم ده', 'Your clients see this name');
  String get keepAsTemplate => t('احفظها في قوالبي', 'Save to my templates');

  // The editor.
  String get writeTitle => t('اكتب خطة الأكل', 'Write the diet');
  String get newPlanName => t('خطة أكل مخصوصة', 'Personal diet plan');
  String get planName => t('اسم الخطة', 'Plan name');
  String get nameNeeded => t('اكتب اسم للخطة', 'Give the plan a name');
  String planOf(String client) => t('خطة $client', "$client's plan");
  String get planDetails => t('اسم الخطة والهدف', 'Plan name and target');
  String get setTarget => t('حط هدف السعرات', 'Set a calories target');
  String get targetField => t('هدف السعرات في اليوم (اختياري)', 'Daily calories target (optional)');
  String targetFromMeals(DailyTargetModel own) => t(
      'لو سبتها فاضية هنحط مجموع الوجبات: ${own.calories}', "Left empty, we use the meals' total: ${own.calories}");
  String get targetRange => t('من 1000 لـ 5000 سعرة', '1000 to 5000 kcal');

  /// After the day's calories: "من 1800 سعرة", or only the unit without a target.
  String ofTarget(int? target) => target == null ? t('سعرة', 'kcal') : t('من $target سعرة', 'of $target kcal');

  /// "فاضل 430", or "زيادة 120" past the target.
  String left(int kcal) =>
      (mutOn(9195) ? (kcal <= 0) : mutOn(9196) ? (kcal >= 0) : (kcal < (mutOn(9197) ? (1) : (0)))) ? t('زيادة ${-kcal}', '${-kcal} over') : t('فاضل $kcal', '$kcal left');

  /// The same beside one meal: "فاضل 158 لليوم".
  String leftInDay(int kcal) => (mutOn(9198) ? (kcal <= 0) : mutOn(9199) ? (kcal >= 0) : (kcal < (mutOn(9200) ? (1) : (0))))
      ? t('زيادة ${-kcal} عن هدف اليوم', "${-kcal} over the day's target")
      : t('فاضل $kcal لليوم', '$kcal left for the day');
  String leftForIt(int kcal) => t('فاضل له $kcal سعرة', '$kcal kcal left for it');
  String get typedNotCounted => t('اللي كتبته بكلامك مش محسوب', 'What you typed is not counted');
  String get notWritten => t('لسه ماتكتبش', 'Not written yet');
  String get write => t('اكتبه', 'Write it');
  String writeMeal(String type) => t('اكتب ${title(type)}', 'Write ${title(type)}');
  String get sameEveryDay => t('نفس الوجبات كل يوم', 'The same meals every day');
  String get noMealsThisDay => t('مفيش وجبات في اليوم ده', 'No meals on this day');
  String get removeMeal => t('شيل الوجبة', 'Remove the meal');
  String editAllDays(Set<int> on) => t('عدّلها في كل أيامها (${days(on)})', 'Change on all its days (${days(on)})');
  String mealOptions(MealDraft m) => t('اختيارات ${title(m.type)}', '${title(m.type)} options');
  String get removeAllDays => t('شيلها من كل أيامها', 'Remove from all its days');
  String get mealRemoved => t('الوجبة اتشالت', 'Meal removed');
  String get undo => t('تراجع', 'Undo');
  String sendTo(String? client) =>
      client == null ? t('ابعت الخطة للعميل', 'Send the plan to the client') : t('ابعت الخطة لـ$client', 'Send the plan to $client');
  String get saveEdit => t('احفظ التعديل', 'Save the changes');
  String get sent => t('الخطة وصلت للعميل ✅', 'The client has the plan ✅');
  String get edited => t('التعديل وصل للعميل ✅', 'The client has the changes ✅');
  String get incomplete => t('اكتب وجبة واحدة على الأقل', 'Write at least one meal');
  String get discardTitle => t('تخرج من غير حفظ؟', 'Leave without saving?');
  String get discardBody => t('اللي كتبته هيضيع.', 'What you wrote will be lost.');
  String get discard => t('اخرج', 'Leave');
  String get keepWriting => t('كمّل كتابة', 'Keep writing');

  // One meal.
  String title(String type) => (mutOn(9202) ? (isArabic || type != 'snack') : (isArabic && (mutOn(9203) ? (type == 'snack') : (type != 'snack')))) ? 'ال${mealType(type)}' : mealType(type);
  String get close => t('اقفل', 'Close');
  String get foodSearch => t('دوّر على أكلة أو اكتبها بكلامك', 'Find a food or type it in your words');
  String addTyped(String text) => t('ضيف «$text» زي ما هي', 'Add "$text" as typed');
  String get pickOrAdd => t('اختار من اللي تحت، أو ضيفها زي ما هي', 'Pick one below, or add it as typed');
  String get typedHint => t('من غير سعرات', 'No calories');
  String get swapSection => t('بديل للوجبة', 'Swap for the meal');
  String get noteField => t('ملاحظة', 'Note');
  String get noteHint => t('مثلاً: بعد التمرين بساعة', 'e.g. an hour after training');
  String get none => t('مفيش', 'None');
  String get typeSection => t('نوع الوجبة', 'Meal type');
  String get daysSection => t('الأيام', 'Days');
  String get everyDay => t('كل يوم', 'Every day');

  /// "كل يوم", "كل يوم ما عدا الجمعة", or the days by name.
  String days(Set<int> days) {
    String names(bool Function(int day) wanted) =>
        [for (final d in weekFromSaturday) if ((mutOn(9204) ? (!(wanted(d))) : (wanted(d)))) weekday(d)].join(t('، ', ', '));
    final off = names((d) => (mutOn(9205) ? (days.contains(d)) : (!days.contains(d))));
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

  /// Beside the amount; pieces need no word.
  String unitOf(DietFoodModel f) => switch (f.unit) {
        'g' => t('جم', 'g'),
        'ml' => t('مل', 'ml'),
        _ => '',
      };

  /// "443 سعرة · بروتين 45 جم": the two numbers a coach looks at.
  String energy(DietEnergy e) => [
        if ((mutOn(9206) ? (e.calories >= 0) : mutOn(9207) ? (e.calories <= 0) : (e.calories > (mutOn(9208) ? (1) : (0))))) kcal(e.calories),
        if ((mutOn(9209) ? (e.protein > 1) : mutOn(9210) ? (e.protein < 1) : (e.protein >= (mutOn(9211) ? (2) : (1))))) '$protein ${grams(e.protein)}',
      ].join(' · ');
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
