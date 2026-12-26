import 'package:gymapp_core/gymapp_core.dart';

/// Arabic / English copy for the coach's diet screens.
class TrainerDietStrings extends DietStrings {
  const TrainerDietStrings(super.isArabic);

  String t(String ar, String en) => isArabic ? ar : en;

  /// The coach reads about a client here, so not "your target" as in the member app.
  @override
  String get dailyTarget => t('الهدف اليومي', 'Daily target');

  String get diet => t('التغذية', 'Diet');
  String get giveDiet => t('اعطِ خطة أكل', 'Give a diet plan');
  String get newDiet => t('خطة أكل جديدة بدلها', 'Replace with a new diet');
  String get noDiet => t('لا توجد خطة أكل بعد', 'No diet plan yet');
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
  String get fillAll => t('اكمل السن والطول والوزن', 'Fill in age, height and weight');
  String howCalculated(DailyTargetModel target) => t(
      'الحرق وقت الراحة ${target.bmr} · مع نشاطه ${target.maintenance} · للهدف ${target.calories} سعرة',
      'At rest ${target.bmr} · with activity ${target.maintenance} · for the goal ${target.calories} kcal');
  String get pickDiet => t('اختار نظام أكل جاهز', 'Pick a ready diet');
  String get preview => t('شكل يوم في الخطة', 'A day on the plan');
  String give(int kcal) => t('اعطِ الخطة · $kcal سعرة', 'Give plan · $kcal kcal');
  String get given => t('تم إعطاء خطة الأكل ✅ وصل إشعار للعميل', 'Diet given ✅ the client is notified');
  String get failed => t('تعذّر الحفظ، حاول مرة أخرى', "Couldn't save. Try again.");
  String get loadFailed => t('تعذّر التحميل', "Couldn't load");
  String get retry => t('جرّب تاني', 'Try again');
  String get notYourClient => t('هذا العميل ليس لديه باقة معك', 'This client has no package with you');
  String lastWeek(ClientDietModel d) => t('آخر ٧ أيام: ${d.mealsDone} من ${d.mealsPlanned} وجبة',
      'Last 7 days: ${d.mealsDone} of ${d.mealsPlanned} meals');
  String get talkAtSession => t('اتكلم معاه عن الالتزام في الحصة الجاية', 'Talk about it at the next session');
  String get onboardingTitle => t('كمّل أونبوردينج العميل', "Complete the client's onboarding");
  String get onboardingBody => t('خطة التمرين اتبعتت. تحب تديله خطة أكل على قد احتياجه دلوقتي؟',
      'The training plan is sent. Give a diet sized for them now?');
  String get later => t('بعدين', 'Later');
  String get dietGoalAny => t('لأي هدف', 'Any goal');
}
