import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/arabic_counts.dart';
import '../data/plan_draft.dart';

/// Arabic / English copy for the coach's plan screens.
class TrainerPlanStrings extends PlanStrings {
  const TrainerPlanStrings(super.isArabic);

  String _t(String ar, String en) => isArabic ? ar : en;

  String get plan => _t('الخطة', 'Plan');
  String get templates => _t('قوالب الخطط', 'Plan templates');
  String get templatesSubtitle => _t('قوالب الجيم وقوالبك', 'Gym templates and yours');
  String get gymTemplates => _t('قوالب الجيم', 'Gym templates');
  String get myTemplates => _t('قوالبي', 'My templates');
  String get sample => _t('نموذج', 'Sample');
  String get givePlan => _t('اعطِ خطة', 'Give a plan');
  String get newPlan => _t('خطة جديدة', 'New plan');
  String get startBlank => _t('ابدأ من الصفر', 'Start blank');
  String get startBlankHint => _t('ابنِ خطة خاصة لهذا العميل', 'Build a plan just for this client');
  String get fromTemplate => _t('ابدأ من قالب', 'Start from a template');
  String get readyPrograms => _t('برامج جاهزة', 'Ready programs');
  String get readyProgramsHint => _t('برامج معروفة عالمياً وفي جيمات مصر – عدّل فيها براحتك',
      'Programs known worldwide and in Egyptian gyms – change anything you like');
  String get allCategories => _t('الكل', 'All');
  String category(ProgramCategory c) => switch (c) {
        ProgramCategory.classic => _t('كلاسيك عالمي', 'Classics'),
        ProgramCategory.egyptian => _t('جيمات مصر', 'Egyptian gyms'),
        ProgramCategory.lifestyle => _t('رمضان والبيت', 'Ramadan & home'),
        ProgramCategory.cardio => _t('كارديو', 'Cardio'),
      };
  String level(bool isBeginner) => isBeginner ? _t('مبتدئ', 'Beginner') : _t('متوسط', 'Intermediate');
  String get assignAsIs => _t('اعطِ كما هي', 'Give as is');
  String get customize => _t('عدّل قبل الإعطاء', 'Customize first');
  String get noPlan => _t('لا توجد خطة بعد', 'No plan yet');
  String get noPlanHint => _t('اكتب للعميل خطة تمشوا عليها سوا في حصصكم.',
      'Write a plan the two of you follow in your sessions.');
  String get editPlan => _t('عدّل الخطة', 'Edit plan');
  String get replacePlan => _t('خطة جديدة بدلها', 'Replace with a new plan');
  String get saveAsTemplate => _t('احفظ كقالب', 'Save as template');
  String get history => _t('الخطط السابقة', 'Previous plans');
  String get planName => _t('اسم الخطة', 'Plan name');
  String get planNameAr => _t('الاسم بالعربي (اختياري)', 'Arabic name (optional)');
  String get goalLabel => _t('الهدف', 'Goal');
  String get goalTextHint => _t('اكتب الهدف', 'Describe the goal');
  String get durationLabel => _t('مدة الخطة', 'Duration');
  String get sameEveryWeek => _t('نفس الأيام كل أسبوع', 'Same days every week');
  String get copyWeekOne => _t('انسخ الأسبوع 1 لكل الأسابيع', 'Copy week 1 to all weeks');
  String get startDate => _t('تبدأ يوم', 'Starts on');
  String get addDay => _t('أضف يوم تمرين', 'Add a workout day');
  String get dayTitle => _t('اسم اليوم', 'Day name');
  String dayHint(int n) => _t('مثال: اليوم ${_letters[n % _letters.length]} – جزء علوي', 'e.g. Day ${'ABCDEFG'[n % 7]} – Upper body');
  String get addExercise => _t('أضف تمرين', 'Add exercise');
  String get duplicateDay => _t('كرّر اليوم', 'Duplicate day');
  String get deleteDay => _t('احذف اليوم', 'Delete day');
  String get assign => _t('اعطِ الخطة', 'Give plan');
  String get saveChanges => _t('احفظ التعديلات', 'Save changes');
  String get saveTemplate => _t('احفظ القالب', 'Save template');
  String get makeMyCopy => _t('اعمل نسخة لي', 'Make my copy');
  String get gymTemplateReadOnly => _t('قالب الجيم يعدّله المدير فقط. اعمل نسخة لك وعدّلها.',
      'Only the manager edits gym templates. Make your own copy to change it.');
  String get assigned => _t('تم إعطاء الخطة ✅ سيصل إشعار للعميل', 'Plan given ✅ the client is notified');
  String get saved => _t('تم الحفظ', 'Saved');
  String get conflict => _t('الخطة اتعدلت من جهاز تاني. افتحها من جديد.', 'The plan was changed elsewhere. Open it again.');
  String get notYourClient => _t('هذا العميل ليس لديه باقة معك', 'This client has no package with you');
  String get unsaved => _t('اللي عملته في الخطة هيضيع.', 'What you changed in the plan will be lost.');
  String get unfinishedTitle => _t('عندك خطة ما كملتهاش', 'You have an unfinished plan');
  String unfinished(String name, int exercises) => [
        if (name.trim().isNotEmpty) isArabic ? '«${name.trim()}»' : '"${name.trim()}"',
        _t(exercisesAr(exercises), exercises == 1 ? '1 exercise' : '$exercises exercises'),
      ].join(' · ');
  String get carryOn => _t('كمّلها', 'Carry on with it');
  String get startAgain => _t('ابدأ من جديد', 'Start again');
  String get saveFailed => _t('تعذّر الحفظ، حاول مرة أخرى', "Couldn't save. Try again.");
  String get incomplete => _t('أكمل اسم الخطة وكل يوم وتمارينه', 'Fill in the plan name and every day with its exercises');
  String workouts(int n) => _t(workoutsAr(n), n == 1 ? '1 workout' : '$n workouts');
  String get deleteTemplate => _t('امسح', 'Delete');
  String deleteTemplateTitle(String name) => _t('تمسح «$name»؟', 'Delete "$name"?');
  String get deleteTemplateBody => _t('العملاء اللي أخدوه خطتهم هتفضل زي ما هي.', 'Clients you gave it to keep their plan.');
  String get templateDeleted => _t('القالب اتمسح', 'Template deleted');
  String get templateNotDeleted => _t('القالب ماتمسحش. جرّب تاني.', "Couldn't delete it. Try again.");
  String templateCopyName(String name) => _t('$name (نسختي)', '$name (my copy)');

  // pt.starter_plan
  String get starterTitle => _t('خطة بداية 3 أيام', '3-day starter plan');
  String get starterHint => _t('ابدأ مع العميل بخطة 3 أيام. لو غاب، الاستقبال يفتح لك برنامج أسبوع من القوالب.',
      'Start your client on a 3-day plan. If they stop coming, the desk unlocks a one-week program from the templates.');
  String get starterBlank => _t('ابنِ خطة 3 أيام', 'Build a 3-day plan');
  String get starterFromProgramHint => _t('أو ابدأ من برنامج جاهز – هناخد أول 3 أيام منه',
      'Or start from a ready program – its first 3 days are used');
  String get programsLocked => _t('القوالب مقفولة 🔒', 'Templates are locked 🔒');
  String get programsLockedHint => _t('لو العضو غاب، الاستقبال يقدر يفتح لك برنامج أسبوع أو 30 يوم من القوالب.',
      'If the member stops coming, the desk can unlock a one-week or 30-day program from the templates.');
  String get weekTitle => _t('برنامج أسبوع', 'One-week program');
  String get monthTitle => _t('برنامج 30 يوم', '30-day program');

  // Plan lengths (pt.starter_plan off): one week by default; 3 days and 4 weeks when switched on.
  String get planLengthLabel => _t('مدة الخطة', 'Plan length');
  String get lengthNotPicked => _t('من غير اختيار: البرنامج بمدته لحد 4 أسابيع، والخطة الفاضية أسبوع.',
      'If you pick none: a program runs its own length, up to 4 weeks, and a blank plan one week.');
  String firstPartOnly(PlanLimit limit) => switch (limit) {
        PlanLimit.threeDayPlan => _t('هيتاخد منه أول 3 أيام', 'Its first 3 days are used'),
        PlanLimit.fourWeekPlan => _t('هيتاخد منه أول 4 أسابيع', 'Its first 4 weeks are used'),
        _ => _t('هيتاخد منه أول أسبوع', 'Its first week is used'),
      };
  String lengthName(PlanLimit limit) => switch (limit) {
        PlanLimit.threeDayPlan => _t('3 أيام', '3 days'),
        PlanLimit.fourWeekPlan => _t('4 أسابيع', '4 weeks'),
        _ => _t('أسبوع', '1 week'),
      };

  String limitTitle(PlanLimit limit) => switch (limit) {
        PlanLimit.oneWeek => weekTitle,
        PlanLimit.thirtyDays => monthTitle,
        PlanLimit.threeDayPlan => _t('خطة 3 أيام', '3-day plan'),
        PlanLimit.weekPlan => _t('خطة أسبوع', 'One-week plan'),
        PlanLimit.fourWeekPlan => _t('خطة 4 أسابيع', '4-week plan'),
        _ => starterTitle,
      };
  String limitHint(PlanLimit limit) => switch (limit) {
        PlanLimit.oneWeek => _t('الاستقبال فتح لك أسبوع عشان العضو يرجع الجيم. اختار قالب أو برنامج جاهز – هناخد أول أسبوع منه، وبعده ادّيله الأكل.',
            'The desk unlocked one week to bring the member back. Pick a template or ready program – its first week is used – then give a diet.'),
        PlanLimit.thirtyDays => _t('الاستقبال فتح لك 30 يوم. اختار قالب أو برنامج جاهز – لحد 4 أسابيع منه، وبعده ادّيله الأكل.',
            'The desk unlocked 30 days. Pick a template or ready program – up to 4 weeks of it – then give a diet.'),
        _ => starterHint,
      };
  String limitBlank(PlanLimit limit) => limit == PlanLimit.starter ? starterBlank : _t('ابنِ من الصفر', 'Build from scratch');
  String limitRules(PlanLimit limit) => switch (limit) {
        PlanLimit.oneWeek => _t('برنامج أسبوع: لحد 7 أيام تمرين، وينتهي بعد 7 أيام.', 'One-week program: up to 7 workout days, ends after 7 days.'),
        PlanLimit.threeDayPlan => _t('خطة 3 أيام: لحد 3 أيام تمرين، وتنتهي بعد 3 أيام.', '3-day plan: up to 3 workout days, ends after 3 days.'),
        PlanLimit.weekPlan => _t('خطة أسبوع: لحد 7 أيام تمرين، وتنتهي بعد 7 أيام.', 'One-week plan: up to 7 workout days, ends after 7 days.'),
        PlanLimit.fourWeekPlan => _t('خطة 4 أسابيع: لحد 4 أسابيع، وتنتهي بعد 28 يوم.', '4-week plan: up to 4 weeks, ends after 28 days.'),
        PlanLimit.thirtyDays => _t('برنامج 30 يوم: لحد 4 أسابيع، وينتهي بعد 30 يوم.', '30-day program: up to 4 weeks, ends after 30 days.'),
        _ => _t('خطة البداية: أسبوع واحد و3 أيام تمرين بالكتير، وتنتهي بعد 3 أيام.',
            'Starter plan: one week, up to 3 workout days, ends after 3 days.'),
      };
  String limitEnds(PlanLimit limit, String date) => _t('${limitTitle(limit)} · آخر يوم $date', '${limitTitle(limit)} · last day $date');
  String limitEnded(PlanLimit limit) => limit.isLength
      ? _t('خلصت ${limitTitle(limit)}. ادّي العميل خطة جديدة.', 'The ${limitTitle(limit).toLowerCase()} is over. Give your client a new plan.')
      : limit.isUnlocked
      ? _t('خلص ${limitTitle(limit)}. لو العضو لسه غايب، اطلب من الاستقبال برنامج تاني.',
          'The ${limitTitle(limit).toLowerCase()} is over. If the member is still away, ask the desk for another.')
      : _t('خلصت خطة البداية. لو العضو غاب، اطلب من الاستقبال يفتح لك برنامج أسبوع أو 30 يوم.',
          'The starter plan is over. If the member stops coming, ask the desk to unlock a one-week or 30-day program.');
  String get starterOnlyError => _t('القوالب لسه مقفولة: اعطِ خطة 3 أيام بس.', 'Templates are still locked: give a 3-day plan only.');
  String get weekOnlyError => _t('الاستقبال فتح أسبوع واحد بس: اعطِ أسبوع لحد 7 أيام تمرين.',
      'The desk unlocked one week only: give one week of up to 7 workout days.');
  String get lengthNotEnabledError => _t('المدة دي مش متاحة في الجيم.', 'This plan length is not switched on for the gym.');
  String lengthOnlyError(PlanLimit limit) => limitRules(limit);
  String get monthOnlyError => _t('الاستقبال فتح 30 يوم: اعطِ لحد 4 أسابيع.', 'The desk unlocked 30 days: give up to 4 weeks.');

  // Exercise sheet
  String get exercise => _t('التمرين', 'Exercise');
  String get searchFailed => _t('ما قدرناش ندور في المكتبة. جرّب تاني أو اكتب الاسم.', 'Could not search the library. Try again, or write the name.');
  String get searchLibrary => _t('ابحث في مكتبة التمارين', 'Search the exercise library');
  String useFreeText(String text) => _t('استخدم «$text» كتمرين حر', 'Use "$text" as a free-text exercise');
  String get fromLibrary => _t('من المكتبة', 'From the library');
  String get setsLabel => _t('المجموعات', 'Sets');
  String get repsLabel => _t('العدات (مثال 8-10)', 'Reps (e.g. 8-10)');
  String get timeLabel => _t('الوقت (ثانية)', 'Time (seconds)');
  String get restLabel => _t('الراحة', 'Rest');
  String get targetWeight => _t('الوزن المستهدف (اختياري)', 'Target weight (optional)');
  String get rpeLabel => _t('RPE (اختياري)', 'RPE (optional)');
  String get notesLabel => _t('ملاحظات للمتدرب', 'Notes for the trainee');
  String get videoError => _t('الصق رابط الفيديو أو سيبه فاضي', 'Paste a link, or leave it empty');
  String get repsError => _t('اكتب رقم أو من كام لكام، زي 10 أو 8-12', 'A number or a range, like 10 or 8-12');
  String timeError(int max) => _t('من 1 لـ $max ثانية', '1 to $max seconds');
  String weightError(int max) => _t('$max كجم بالكتير', '$max kg at most');
  String get videoLabel => _t('رابط فيديو الأداء (اختياري)', 'How-to video link (optional)');
  String get done => _t('تم', 'Done');
  String get remove => _t('احذف', 'Remove');

  static const _letters = ['أ', 'ب', 'ج', 'د', 'هـ', 'و', 'ز'];

}
