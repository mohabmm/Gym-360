import 'package:gymapp_core/gymapp_core.dart';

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
        if (d.calories > 0) kcal(d.calories),
        if (d.mealsPerDay > 0) t(_meals.of(d.mealsPerDay), d.mealsPerDay == 1 ? '1 meal' : '${d.mealsPerDay} meals'),
      ].join(' · ');

  /// The same in a list to pick from: "تنشيف · 2000 سعرة".
  String option(DietTemplateModel d) => [d.displayName(isArabic), if (d.calories > 0) kcal(d.calories)].join(' · ');

  String get edit => t('عدّل', 'Edit');
  String get delete => t('امسح', 'Delete');
  String deleteTitle(String name) => t('تمسح «$name»؟', 'Delete "$name"?');
  String get deleteBody => t('العملاء اللي أخدوه خطتهم هتفضل زي ما هي.', 'Clients you gave it to keep their plan.');
  String get keep => t('لأ', 'No');
  String get deleted => t('القالب اتمسح', 'Template deleted');
  String get deleteFailed => t('القالب ماتمسحش. جرّب تاني.', "Couldn't delete it. Try again.");

  // Giving it.
  String get share => t('ابعته لعملائك', 'Give to clients');
  String get shareTitle => t('ابعت خطة الأكل', 'Give the diet');
  String get search => t('دوّر على عميل', 'Find a client');
  String get all => t('كل العملاء', 'All clients');
  String get noClients => t('مفيش عملاء عندهم باقة شغالة معاك', 'No clients with an active package with you');
  String get noMatch => t('مفيش عميل بالاسم ده', 'No client by that name');
  String get unnamed => t('عميل', 'Client');
  String get noPlanNow => t('مفيش خطة أكل', 'No diet plan');
  String follows(DietClientModel c) => t('ماشي على: ${c.displayPlan(true)}', 'Follows: ${c.displayPlan(false)}');
  String get sizeTip => t('كل عميل هياخد الكميات زي ما كتبتها. دوس على السعرات لو عايز تظبطها له.',
      'Everyone gets the amounts you wrote. Tap the calories to size it for a client.');
  String get asWrittenTip => t('الأكل مكتوب بكلامك من غير سعرات، فهيوصل زي ما كتبته.', 'The food is in your own words, with no calories, so it is given as written.');
  String sizeOf(String name) => t('ظبط السعرات لـ$name', 'Size for $name');
  String sendToMany(int n) => n == 0 ? t('اختار عميل', 'Choose a client') : t('ابعتها ${_to(n)}', n == 1 ? 'Give to 1 client' : 'Give to $n clients');
  String shared(int n) => t('الخطة وصلت ${_to(n)} ✅', n == 1 ? '1 client has the plan ✅' : '$n clients have the plan ✅');

  /// "لعميلين", "لـ3 عملاء".
  String _to(int n) => n <= 2 ? 'ل${_clients.of(n)}' : 'لـ${_clients.of(n)}';

  String get replaceTitleOne => t('عنده خطة أكل دلوقتي', 'They have a diet now');
  String get replaceTitle => t('عندهم خطة أكل دلوقتي', 'They have a diet now');
  String replaceBody(List<String> names) => names.length == 1
      ? t('الخطة الجديدة هتاخد مكان خطة الأكل اللي ماشي عليها ${names.single}.', 'The new plan replaces the one ${names.single} follows now.')
      : t('الخطة الجديدة هتاخد مكان خطط: ${names.join('، ')}.', 'The new plan replaces the ones they follow now: ${names.join(', ')}.');
  String get replace => t('ابعت الجديدة', 'Give the new one');
  String get back => t('رجوع', 'Back');
  String get someoneLeft => t('حد من اللي اخترتهم مابقاش عنده باقة شغالة معاك.', 'Someone you chose no longer has an active package with you.');

  // Sizing it for one client.
  String writtenFor(int kcal) => t('القالب مكتوب على $kcal سعرة', 'The template is written for $kcal kcal');
  String get perDay => t('سعرة في اليوم', 'kcal a day');
  String get fromBody => t('احسبها من سنه وطوله ووزنه', 'Work it out from age, height and weight');
  String onlyBetween(DietSizes s) => t('القالب ده يتظبط من ${s.min} لـ ${s.max} سعرة بس', 'This template can be sized from ${s.min} to ${s.max} kcal only');
  String get typedStays => t('الأكل اللي كتبته بكلامك هيفضل زي ما هو', 'Food you typed in your words stays as written');
}
