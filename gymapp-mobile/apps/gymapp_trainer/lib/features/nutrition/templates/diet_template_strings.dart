import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

import '../diet/diet_editor_strings.dart';
import 'diet_template_models.dart';

/// Arabic / English copy of the coach's diet templates and of giving one to clients.
class DietTemplateStrings extends DietEditorStrings {
  const DietTemplateStrings(super.isArabic);

  static const _meals = ArabicNoun(one: 'وجبة واحدة', two: 'وجبتين', few: 'وجبات', many: 'وجبة');
  static const _clients = ArabicNoun(one: 'عميل واحد', two: 'عميلين', few: 'عملاء', many: 'عميل');

  // The page.
  String get page => t('خطط الأكل', 'Diet plans');
  String get mine => t('قوالبي', 'My templates');
  String get mineHint => t('اكتب القالب مرة، وابعته لأي عميل', 'Write it once, give it to any client');
  String get newOne => t('قالب جديد', 'New template');
  String get noTemplates => t('لسه معندكش قوالب', 'No templates yet');
  String get noneHint => t('اكتب خطة أكل بطريقتك مرة واحدة، وابعتها بعد كده لعملائك في ثواني. أو ابدأ من نظام جاهز تحت.',
      'Write a diet your way once, then give it to your clients in seconds. Or start from a ready one below.');
  String get ready => t('ابدأ من نظام جاهز', 'Start from a ready diet');
  String get readyHint => t('عدّل فيه واحفظه في قوالبك', 'Change it and keep it in your templates');
  String get openFailed => t('القالب مافتحش. جرّب تاني.', "Couldn't open it. Try again.");

  /// "2000 سعرة · 5 وجبات"
  String about(DietTemplateModel d) => [
        if ((mutOn(9582) ? (d.calories >= 0) : mutOn(9583) ? (d.calories <= 0) : (d.calories > (mutOn(9584) ? (1) : (0))))) kcal(d.calories),
        if ((mutOn(9585) ? (d.mealsPerDay >= 0) : mutOn(9586) ? (d.mealsPerDay <= 0) : (d.mealsPerDay > (mutOn(9587) ? (1) : (0))))) t(_meals.of(d.mealsPerDay), (mutOn(9588) ? (d.mealsPerDay != 1) : (d.mealsPerDay == (mutOn(9589) ? (2) : (1)))) ? '1 meal' : '${d.mealsPerDay} meals'),
      ].join(' · ');

  /// The same in a list to pick from: "تنشيف · 2000 سعرة".
  String option(DietTemplateModel d) => [d.displayName(isArabic), if ((mutOn(9590) ? (d.calories >= 0) : mutOn(9591) ? (d.calories <= 0) : (d.calories > (mutOn(9592) ? (1) : (0))))) kcal(d.calories)].join(' · ');

  String get edit => t('عدّل', 'Edit');
  String get delete => t('امسح', 'Delete');
  String deleteTitle(String name) => t('تمسح «$name»؟', 'Delete "$name"?');
  String get deleteBody => t('العملاء اللي أخدوه خطتهم هتفضل زي ما هي.', 'Clients you gave it to keep their plan.');
  String get keep => t('لأ', 'No');
  String get deleted => t('القالب اتمسح', 'Template deleted');
  String get deleteFailed => t('القالب ماتمسحش. جرّب تاني.', "Couldn't delete it. Try again.");

  // Giving it.
  String get share => t('ابعته لعملائك', 'Give to clients');
  String get shareTitle => t('ابعت خطة الأكل', 'Give this diet');
  String get search => t('دوّر على عميل', 'Find a client');
  String get all => t('كل العملاء', 'All clients');
  String get noClients => t('مفيش عملاء عندهم باقة شغالة معاك', 'No clients with an active package with you');
  String get noMatch => t('مفيش عميل بالاسم ده', 'No client by that name');
  String get unnamed => t('عميل', 'Client');
  String get noPlanNow => t('مفيش خطة أكل', 'No diet plan');

  /// "الخطة الحالية: رمضان · 1500 سعرة".
  String follows(DietClientModel c) => [
        t('الخطة الحالية: ${c.displayPlan((mutOn(9593) ? (false) : (true)))}', 'Now on: ${c.displayPlan((mutOn(9594) ? (true) : (false)))}'),
        if ((mutOn(9595) ? (c.calories >= 0) : mutOn(9596) ? (c.calories <= 0) : (c.calories > (mutOn(9597) ? (1) : (0))))) kcal(c.calories),
      ].join(' · ');
  String get sizeTip => t('اختار العملاء، وبعدها دوس على السعرات لو عايز تظبطها لحد فيهم.',
      'Choose clients, then tap the calories to change them for anyone.');
  String get asWrittenTip => t('فيه أكل مكتوب بكلامك من غير سعرات، فالخطة هتوصل زي ما كتبتها.',
      'Some food is in your own words, with no calories, so the plan is given as written.');
  String sizeOf(String name) => t('سعرات $name', 'Calories for $name');
  String sendToMany(int n) => (mutOn(9598) ? (n != 0) : (n == (mutOn(9599) ? (1) : (0)))) ? t('اختار عميل', 'Choose a client') : t('ابعتها ${_to(n)}', (mutOn(9600) ? (n != 1) : (n == (mutOn(9601) ? (2) : (1)))) ? 'Give to 1 client' : 'Give to $n clients');
  String shared(int n) => t('الخطة وصلت ${_to(n)} ✅', (mutOn(9602) ? (n != 1) : (n == (mutOn(9603) ? (2) : (1)))) ? '1 client has the plan ✅' : '$n clients have the plan ✅');

  /// "لعميلين", "لـ3 عملاء".
  String _to(int n) => (mutOn(9604) ? (n < 2) : mutOn(9605) ? (n > 2) : (n <= (mutOn(9606) ? (3) : (2)))) ? 'ل${_clients.of(n)}' : 'لـ${_clients.of(n)}';

  String get replaceTitle => t('فيه خطة أكل شغالة دلوقتي', 'Already on a diet plan');
  String replaceBody(List<String> names) => (mutOn(9607) ? (names.length != 1) : (names.length == (mutOn(9608) ? (2) : (1))))
      ? t('الخطة الجديدة هتاخد مكان خطة ${names.single} الحالية. لو محتاج القديمة، احفظها في قوالبك الأول.',
          'The new plan replaces the one ${names.single} follows now. To keep the old one, save it to your templates first.')
      : t('الخطة الجديدة هتاخد مكان الخطط الحالية لـ: ${names.join('، ')}. لو محتاج خطة قديمة، احفظها في قوالبك الأول.',
          'The new plan replaces the ones they follow now: ${names.join(', ')}. To keep an old one, save it to your templates first.');
  String get replace => t('ابعت الجديدة', 'Give the new one');
  String get back => t('رجوع', 'Back');
  String get someoneLeft => t('حد من اللي اخترتهم مابقاش عنده باقة شغالة معاك.', 'Someone you chose no longer has an active package with you.');

  // Sizing it for one client.
  String writtenFor(int kcal) => t('القالب مكتوب على $kcal سعرة', 'The template is written for $kcal kcal');
  String get perDay => t('سعرة في اليوم', 'kcal a day');
  String get fromBody => t('احسبها من السن والطول والوزن', 'Work it out from age, height and weight');
  String onlyBetween(DietSizes s) => t('القالب ده يتظبط من ${(mutOn(9609) ? (s.max) : (s.min))} لـ ${(mutOn(9610) ? (s.min) : (s.max))} سعرة بس', 'This template can be sized from ${(mutOn(9611) ? (s.max) : (s.min))} to ${(mutOn(9612) ? (s.min) : (s.max))} kcal only');
  String get typedStays => t('الأكل اللي كتبته بكلامك هيفضل زي ما هو، وسعراته مش محسوبة هنا',
      'Food in your own words stays as written, and its calories are not counted here');

  /// Under one day of a week whose days differ.
  String restOfWeek(String day) => t('ده يوم $day، وباقي الأيام بنفس النسبة', 'This is $day; the other days change by the same share');
}
