import 'package:gymapp_core/gymapp_core.dart';

import 'diet_draft.dart';
import 'diet_editor_strings.dart';
import 'diet_week.dart';

/// Arabic / English copy of the food tab on a client's page.
class ClientDietStrings extends DietEditorStrings {
  const ClientDietStrings(super.isArabic);

  static const _meals = ArabicNoun(one: 'وجبة واحدة', two: 'وجبتين', few: 'وجبات', many: 'وجبة');

  String get edit => t('عدّل', 'Edit');
  String get planMeals => t('كل وجبات الخطة', "All the plan's meals");
  String get todayMeals => t('وجبات النهارده', "Today's meals");
  String get noMealsToday => t('مفيش وجبات مكتوبة للنهارده', 'No meals written for today');
  String get last7Days => t('آخر 7 أيام', 'Last 7 days');
  String get today => t('النهارده', 'Today');

  /// "1800 سعرة · بروتين 140 جم": the two numbers a coach looks at.
  String planTarget(DietPlanModel p) => [
        if (p.dailyCalories > 0) kcal(p.dailyCalories),
        if (p.proteinGrams > 0) '$protein ${grams(p.proteinGrams)}',
      ].join(' · ');

  /// "الفطار · 420 سعرة · السبت، الأحد": a meal in the whole plan, under the word today's list uses.
  String mealLine(MealDraft m, {required bool everyDay}) => [
        slot(DietMealModel(mealType: m.type, name: m.title(true), description: m.title(false))),
        if (m.plate.calories > 0) kcal(m.plate.calories),
        if (!everyDay) days(m.days),
      ].join(' · ');

  /// After the ticked meals' number: "من 21 وجبة".
  String ofMeals(DietWeek w) => t('من ${_meals.of(w.planned)}', 'of ${w.planned} meals');

  /// A day for a screen reader: "الخميس: 1 من 3".
  String daySummary(DietDayAdherenceModel d) =>
      t('${_dayName(d)}: ${d.mealsDone} من ${d.mealsPlanned}', '${_dayName(d)}: ${d.mealsDone} of ${d.mealsPlanned}');

  String _dayName(DietDayAdherenceModel d) => weekday(d.date.weekday % 7);

  /// One sentence to open the talk with. It says "ticked", not "ate": that is what is known.
  String weekTalk(DietWeek w) {
    final day = w.dayToAskAbout;
    if (w.isEmpty) return t('الخطة لسه في أول يوم. من بكرة هيبان هنا علّم على إيه', 'The first day on the plan. From tomorrow you see here what they ticked');
    if (day == null) return t('علّم على كل وجباته. قوله برافو في الحصة الجاية', 'They ticked every meal. Say well done at the next session');
    return w.silentDays > 1 ? _askAboutPlan(w) : _askAbout(day);
  }

  String _askAboutPlan(DietWeek w) {
    final silent = ArabicNoun.days.of(w.silentDays);
    return w.isBackToday
        ? t('بقاله $silent ماعلّمش، ورجع النهارده. اسأله إيه اللي وقّفه', 'Back today after ${w.silentDays} days with no meal ticked. Ask what stopped them')
        : t('بقاله $silent ماعلّمش على ولا وجبة. اسأله الخطة مناسباه ولا لأ', 'No meal ticked for ${w.silentDays} days. Ask if the plan suits them');
  }

  String _askAbout(DietDayAdherenceModel d) => d.mealsDone == 0
      ? t('اسأله عن ${_dayName(d)}: ماعلّمش على ولا وجبة', 'Ask about ${_dayName(d)}: no meal ticked')
      : t('اسأله عن ${_dayName(d)}: علّم على ${_meals.of(d.mealsDone)} من ${d.mealsPlanned}',
          'Ask about ${_dayName(d)}: ${d.mealsDone} of ${d.mealsPlanned} meals ticked');
}
