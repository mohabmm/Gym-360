import 'package:gymapp_core/gymapp_core.dart';

import 'diet_draft.dart';
import 'diet_week.dart';

/// Arabic / English copy for the coach's diet screens.
class TrainerDietStrings extends DietStrings {
  const TrainerDietStrings(super.isArabic);

  String _t(String ar, String en) => isArabic ? ar : en;

  /// The coach reads about a client here, so not "your target" as in the member app.
  @override
  String get dailyTarget => _t('الهدف اليومي', 'Daily target');

  String get diet => _t('التغذية', 'Diet');
  String get giveDiet => _t('اعطِ خطة أكل', 'Give a diet plan');
  String get newDiet => _t('خطة أكل جديدة بدلها', 'Replace with a new diet');
  String get noDiet => _t('لا توجد خطة أكل بعد', 'No diet plan yet');
  String get noDietHint => _t('اختار نظام جاهز على قد سعراته، أو اكتب الوجبات بنفسك. أول ما تحفظ تظهر عنده في الرئيسية.',
      'Pick a ready diet sized for them, or write the meals yourself. It shows on their home as soon as you save.');
  String get calculator => _t('حساب السعرات', 'Calorie calculator');
  String get sexLabel => _t('النوع', 'Sex');
  String get ageLabel => _t('السن', 'Age');
  String get heightLabel => _t('الطول (سم)', 'Height (cm)');
  String get weightLabel => _t('الوزن (كجم)', 'Weight (kg)');
  String get activityLabel => _t('النشاط', 'Activity');
  String get goalLabel => _t('الهدف', 'Goal');
  String get prefilled => _t('من بروفايل العميل وآخر قياس – راجعها', "From the client's profile and last measurement – check them");
  String get calculate => _t('احسب', 'Calculate');
  String get fillAll => _t('اكمل السن والطول والوزن', 'Fill in age, height and weight');
  String howCalculated(DailyTargetModel t) => _t(
      'الحرق وقت الراحة ${t.bmr} · مع نشاطه ${t.maintenance} · للهدف ${t.calories} سعرة',
      'At rest ${t.bmr} · with activity ${t.maintenance} · for the goal ${t.calories} kcal');
  String get pickDiet => _t('اختار نظام أكل جاهز', 'Pick a ready diet');
  String get preview => _t('شكل يوم في الخطة', 'A day on the plan');
  String give(int kcal) => _t('اعطِ الخطة · $kcal سعرة', 'Give plan · $kcal kcal');
  String get given => _t('تم إعطاء خطة الأكل ✅ وصل إشعار للعميل', 'Diet given ✅ the client is notified');
  String get failed => _t('تعذّر الحفظ، حاول مرة أخرى', "Couldn't save. Try again.");
  String get loadFailed => _t('تعذّر التحميل', "Couldn't load");
  String get retry => _t('جرّب تاني', 'Try again');
  String get notYourClient => _t('هذا العميل ليس لديه باقة معك', 'This client has no package with you');
  String get onboardingTitle => _t('كمّل أونبوردينج العميل', "Complete the client's onboarding");
  String get onboardingBody => _t('خطة التمرين اتبعتت. تحب تديله خطة أكل على قد احتياجه دلوقتي؟',
      'The training plan is sent. Give a diet sized for them now?');
  String get later => _t('بعدين', 'Later');
  String get dietGoalAny => _t('لأي هدف', 'Any goal');

  // Ready or written.
  String get startTitle => _t('هتبدأ منين؟', 'Where do you start?');
  String get startReady => _t('نظام جاهز على قد سعراته', 'A ready diet sized for them');
  String get startReadyHint => _t('بنحسب سعراته وبتختار نظام أكل مصري، وتقدر تعدّل فيه', 'We work out their calories, you pick a diet and can change it');
  String get startWritten => _t('أكتبها بنفسي', 'Write it myself');
  String get startWrittenHint => _t('وجبة وجبة، من القايمة أو بكلامك', 'Meal by meal, from the list or in your words');
  String get editFirst => _t('عدّل الوجبات الأول', 'Change the meals first');
  String get editDiet => _t('عدّل الخطة', 'Edit the plan');

  // The editor.
  String get writeTitle => _t('اكتب خطة الأكل', 'Write the diet');
  String get newPlanName => _t('خطة أكل مخصوصة', 'Personal diet plan');
  String get planName => _t('اسم الخطة', 'Plan name');
  String get targetField => _t('هدف السعرات في اليوم (اختياري)', 'Daily calories target (optional)');
  String targetFromMeals(int kcal) => _t('لو سبتها فاضية هنحط مجموع الوجبات: $kcal', "Left empty, we use the meals' total: $kcal");
  String get targetRange => _t('من 1000 لـ 5000 سعرة', '1000 to 5000 kcal');
  String get everyDayMeals => _t('وجبات كل يوم', 'Meals, every day');
  String mealsOn(int day) => _t('وجبات ${weekday(day)}', 'Meals on ${weekday(day)}');
  String get noMeals => _t('ابدأ بأول وجبة', 'Start with the first meal');
  String get noMealsThisDay => _t('مفيش وجبات في اليوم ده', 'No meals on this day');
  String get removeMeal => _t('شيل الوجبة', 'Remove the meal');
  String editOn(int day) => _t('عدّلها في ${weekday(day)} بس', 'Change on ${weekday(day)} only');
  String editAllDays(Set<int> on) => _t('عدّلها في كل أيامها (${days(on)})', 'Change on all its days (${days(on)})');
  String get editOneDay => _t('عدّلها في يوم واحد بس', 'Change on one day only');
  String get whichDay => _t('أنهي يوم؟', 'Which day?');
  String removeOn(int day) => _t('شيلها من ${weekday(day)} بس', 'Remove from ${weekday(day)} only');
  String get removeAllDays => _t('شيلها من كل أيامها', 'Remove from all its days');
  String get mealRemoved => _t('الوجبة اتشالت', 'Meal removed');
  String get undo => _t('تراجع', 'Undo');
  String get send => _t('ابعت الخطة للعميل', 'Send the plan to the client');
  String get saveEdit => _t('احفظ التعديل', 'Save the changes');
  String get sent => _t('الخطة وصلت للعميل ✅', 'The client has the plan ✅');
  String get edited => _t('التعديل وصل للعميل ✅', 'The client has the changes ✅');
  String get incomplete => _t('اكتب اسم الخطة ووجبة واحدة على الأقل', 'Give the plan a name and at least one meal');
  String get discardTitle => _t('تخرج من غير حفظ؟', 'Leave without saving?');
  String get discardBody => _t('اللي كتبته هيضيع.', 'What you wrote will be lost.');
  String get discard => _t('اخرج', 'Leave');
  String get keepWriting => _t('كمّل كتابة', 'Keep writing');

  // One meal.
  String get close => _t('اقفل', 'Close');
  String get foodSearch => _t('دوّر على أكلة أو اكتبها بكلامك', 'Find a food or type it in your words');
  String addTyped(String text) => _t('ضيف «$text» زي ما هي', 'Add "$text" as typed');
  String get pickOrAdd => _t('اختار من اللي تحت، أو ضيفها زي ما هي', 'Pick one below, or add it as typed');
  String get typedHint => _t('من غير سعرات', 'No calories');
  String get swapSection => _t('بديل للوجبة (اختياري)', 'Swap for the meal (optional)');
  String get noteField => _t('ملاحظة (اختياري)', 'Note (optional)');
  String get noteHint => _t('مثلاً: بعد التمرين بساعة', 'e.g. an hour after training');
  String get daysSection => _t('الأيام', 'Days');
  String get everyDay => _t('كل يوم', 'Every day');

  /// "كل يوم", "كل يوم ما عدا الجمعة", or the days by name.
  String days(Set<int> days) {
    String names(bool Function(int day) wanted) =>
        [for (final d in weekFromSaturday) if (wanted(d)) weekday(d)].join(_t('، ', ', '));
    final off = names((d) => !days.contains(d));
    return switch (days.length) {
      7 => everyDay,
      6 => _t('كل يوم ما عدا $off', 'Every day except $off'),
      _ => names(days.contains),
    };
  }

  String get done => _t('تمام', 'Done');
  String get less => _t('أقل', 'Less');
  String get more => _t('أكتر', 'More');
  String get remove => _t('شيل', 'Remove');
  String amountOf(DietFoodModel f) => _t('كمية ${f.displayName(isArabic)}', 'Amount of ${f.displayName(isArabic)}');
  String unit(String unit) => switch (unit) {
        'g' => _t('جم', 'g'),
        'ml' => _t('مل', 'ml'),
        _ => _t('عدد', 'pcs'),
      };

  /// "443 سعرة · بروتين 45 جم": the two numbers a coach looks at.
  String energy(double calories, double proteinGrams) => [
        if (calories > 0) kcal(calories),
        if (proteinGrams >= 1) '$protein ${grams(proteinGrams)}',
      ].join(' · ');

  // The client's tab.
  static const _meals = ArabicNoun(one: 'وجبة واحدة', two: 'وجبتين', few: 'وجبات', many: 'وجبة');

  String get edit => _t('عدّل', 'Edit');
  String get planMeals => _t('كل وجبات الخطة', "All the plan's meals");
  String get todayMeals => _t('وجبات النهارده', "Today's meals");
  String get noMealsToday => _t('مفيش وجبات مكتوبة للنهارده', 'No meals written for today');
  String get last7Days => _t('آخر 7 أيام', 'Last 7 days');
  String get today => _t('النهارده', 'Today');

  /// "1800 سعرة · بروتين 140 جم": the two numbers a coach looks at.
  String planTarget(DietPlanModel p) => energy(p.dailyCalories.toDouble(), p.proteinGrams.toDouble());

  /// After the ticked meals' number: "من 21 وجبة".
  String ofMeals(DietWeek w) => _t('من ${_meals.of(w.planned)}', 'of ${w.planned} meals');

  /// A day for a screen reader: "الخميس: 1 من 3".
  String daySummary(DietDayAdherenceModel d) => _t('${_dayName(d)}: ${d.mealsDone} من ${d.mealsPlanned}', '${_dayName(d)}: ${d.mealsDone} of ${d.mealsPlanned}');

  String _dayName(DietDayAdherenceModel d) => weekday(d.date.weekday % 7);

  /// One sentence to open the talk with. It says "ticked", not "ate": that is what is known.
  String weekTalk(DietWeek w) {
    final day = w.dayToAskAbout;
    if (w.isEmpty) return _t('الخطة لسه في أول يوم. من بكرة هيبان هنا علّم على إيه', 'The first day on the plan. From tomorrow you see here what they ticked');
    if (day == null) return _t('علّم على كل وجباته. قوله برافو في الحصة الجاية', 'They ticked every meal. Say well done at the next session');
    if (w.silentDays > 1) {
      return _t('ماعلّمش على ولا وجبة من ${ArabicNoun.days.of(w.silentDays)}. اسأله الخطة مناسباه ولا لأ',
          'No meal ticked for ${w.silentDays} days. Ask if the plan suits them');
    }
    return _askAbout(day);
  }

  String _askAbout(DietDayAdherenceModel d) => d.mealsDone == 0
      ? _t('اسأله عن ${_dayName(d)}: ماعلّمش على ولا وجبة', 'Ask about ${_dayName(d)}: no meal ticked')
      : _t('اسأله عن ${_dayName(d)}: علّم على ${_meals.of(d.mealsDone)} من ${d.mealsPlanned}',
          'Ask about ${_dayName(d)}: ${d.mealsDone} of ${d.mealsPlanned} meals ticked');
}
