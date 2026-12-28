import 'package:gymapp_core/gymapp_core.dart';

import 'body_limits.dart';

/// Arabic / English copy for the coach's diet screens.
class TrainerDietStrings extends DietStrings {
  const TrainerDietStrings(super.isArabic);

  String t(String ar, String en) => isArabic ? ar : en;

  /// The coach reads about a client here, so not "your target" as in the member app.
  @override
  String get dailyTarget => t('الهدف اليومي', 'Daily target');

  String get diet => t('التغذية', 'Diet');
  String get giveDiet => t('اديله خطة أكل', 'Give a diet plan');
  String get newDiet => t('خطة أكل جديدة بدلها', 'Replace with a new diet');
  String get noDiet => t('لسه مفيش خطة أكل', 'No diet plan yet');
  String get noDietHint => t('اختار نظام جاهز على قد سعراته، أو اكتب الوجبات بنفسك. أول ما تحفظ تظهر عنده في الرئيسية.',
      'Pick a ready diet sized for them, or write the meals yourself. It shows on their home as soon as you save.');
  String get calculator => t('حساب السعرات', 'Calorie calculator');
  String get sexLabel => t('النوع', 'Sex');
  String get ageLabel => t('السن', 'Age');
  String get heightLabel => t('الطول (سم)', 'Height (cm)');
  String get weightLabel => t('الوزن (كجم)', 'Weight (kg)');
  String get activityLabel => t('النشاط', 'Activity');
  String get goalLabel => t('الهدف', 'Goal');
  String get prefilled => t('من بروفايل العميل وآخر قياس – راجعها', "From the client's profile and last measurement – check them");
  String get calculate => t('احسب', 'Calculate');
  String get fillAll => t('اختار ذكر أو أنثى، واكمل السن والطول والوزن', 'Pick male or female, and fill in age, height and weight');
  String outside(BodyLimit limit) => switch (limit) {
        BodyLimit.age => t('السن من ${limit.min} لـ ${limit.max}', 'Age: ${limit.min} to ${limit.max}'),
        BodyLimit.height => t('الطول من ${limit.min} لـ ${limit.max} سم', 'Height: ${limit.min} to ${limit.max} cm'),
        BodyLimit.weight => t('الوزن من ${limit.min} لـ ${limit.max} كجم', 'Weight: ${limit.min} to ${limit.max} kg'),
      };
  String howCalculated(DailyTargetModel target) => t(
      'الحرق وقت الراحة ${target.bmr} · مع نشاطه ${target.maintenance} · للهدف ${target.calories} سعرة',
      'At rest ${target.bmr} · with activity ${target.maintenance} · for the goal ${target.calories} kcal');
  String get pickDiet => t('اختار نظام أكل جاهز', 'Pick a ready diet');

  /// "شكل يوم في الخطة · 1370 سعرة · بروتين 98 جم": what a coach checks before giving it.
  String previewOf(DietDayModel day) {
    final eaten = day.meals.fold(0.0, (sum, m) => sum + m.protein);
    return [t('شكل يوم في الخطة', 'A day on the plan'), kcal(day.calories), if (eaten >= 1) '$protein ${grams(eaten)}'].join(' · ');
  }

  String give(int kcal) => t('اعطِ الخطة · $kcal سعرة', 'Give plan · $kcal kcal');
  String get given => t('تم إعطاء خطة الأكل ✅ وصل إشعار للعميل', 'Diet given ✅ the client is notified');
  String get failed => t('تعذّر الحفظ، حاول مرة أخرى', "Couldn't save. Try again.");
  String get loadFailed => t('تعذّر التحميل', "Couldn't load");
  String get retry => t('جرّب تاني', 'Try again');
  String get notYourClient => t('هذا العميل ليس لديه باقة معك', 'This client has no package with you');
  String get onboardingTitle => t('خطة الأكل كمان؟', 'Add a diet plan too?');
  String get onboardingBody => t('خطة التمرين وصلت للعميل. تحب تديله خطة أكل على قد احتياجه دلوقتي؟',
      'The client has the training plan. Give them a diet sized for them now?');
  String get later => t('بعدين', 'Later');
  String use(int kcal) => t('خد $kcal سعرة', 'Use $kcal kcal');
  String get dietGoalAny => t('لأي هدف', 'Any goal');
}
