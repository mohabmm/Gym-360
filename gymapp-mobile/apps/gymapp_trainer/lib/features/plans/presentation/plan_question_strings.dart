import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/arabic_counts.dart';
import '../data/plan_draft.dart';
import 'trainer_plan_strings.dart';

/// "You have an unfinished plan": what it is called and how much is in it.
extension UnfinishedPlanStrings on TrainerPlanStrings {
  String get unfinishedTitle => isArabic ? 'عندك خطة ما كملتهاش' : 'You have an unfinished plan';
  String get carryOn => isArabic ? 'كمّلها' : 'Carry on with it';
  String get startAgain => isArabic ? 'ابدأ من جديد' : 'Start again';

  String unfinished(PlanDraft plan) {
    final name = ((isArabic ? plan.nameAr : null) ?? plan.name).trim();
    final exercises = plan.weeks.expand((week) => week).fold(0, (sum, day) => sum + day.exercises.length);
    return [
      if (name.isNotEmpty) isArabic ? '«$name»' : '"$name"',
      if (isArabic) exercisesAr(exercises) else exercises == 1 ? '1 exercise' : '$exercises exercises',
    ].join(' · ');
  }
}

/// Deleting one of the coach's own templates.
extension TemplateDeletionStrings on TrainerPlanStrings {
  String get deleteTemplate => isArabic ? 'امسح' : 'Delete';
  String get deleteTemplateBody =>
      isArabic ? 'العملاء اللي أخدوه خطتهم هتفضل زي ما هي.' : 'Clients you gave it to keep their plan.';
  String get templateDeleted => isArabic ? 'القالب اتمسح' : 'Template deleted';
  String get templateNotDeleted => isArabic ? 'القالب ماتمسحش. جرّب تاني.' : "Couldn't delete it. Try again.";

  String deleteTemplateTitle(PlanTemplateSummaryModel template) {
    final name = template.displayName(isArabic);
    return isArabic ? 'تمسح «$name»؟' : 'Delete "$name"?';
  }
}
