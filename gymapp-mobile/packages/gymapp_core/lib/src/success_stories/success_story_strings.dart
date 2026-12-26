import 'package:gymapp_core/mut_switch.dart'; import '../progress_journey/progress_journey_model.dart';
import 'success_story.dart';

/// pt.success_stories wording, Egyptian Arabic first with the English counterpart.
class SuccessStoryStrings {
  final bool isArabic;

  const SuccessStoryStrings(this.isArabic);

  String _t(String ar, String en) => (mutOn(2850) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String get peopleLikeYou => _t('ناس زيك في الجيم', 'People like you at this gym');
  String get sameCoach => _t('نفس الكابتن', 'Same coach');
  String get before => _t('قبل', 'Before');
  String get after => _t('بعد', 'After');
  String get anonymousMember => _t('عضو في الجيم', 'A gym member');

  String get shareTitle => _t('شارك قصتك', 'Share your story');
  String get shareIntro => _t('اختار صورة "قبل" وصورة "بعد" (بينهم 4 أسابيع على الأقل). الجيم هيراجعها قبل ما تظهر لأعضاء تانيين.',
      'Pick a "before" and an "after" photo (at least 4 weeks apart). The gym reviews it before other members see it.');
  String get pickBefore => _t('اختار صورة قبل', 'Pick the before photo');
  String get pickAfter => _t('اختار صورة بعد', 'Pick the after photo');
  String get notEnoughPhotos => _t('محتاج صورتين على الأقل بينهم 4 أسابيع. ارفع صور من صفحة الصور.',
      'You need two photos at least 4 weeks apart. Add photos on the Photos page.');
  String get tooClose => _t('الصورتين لازم يكون بينهم 4 أسابيع على الأقل', 'The photos must be at least 4 weeks apart');
  String get anonymous => _t('من غير اسمي', 'Hide my name');
  String get anonymousHint => _t('هيظهر "عضو في الجيم" بدل اسمك', 'Shows "A gym member" instead of your name');
  String get consent => _t(
      'أوافق إن الجيم يعرض الصورتين ونتيجتي لأعضاء الجيم داخل التطبيق بس. أقدر أسحبها في أي وقت.',
      'I agree the gym may show these two photos and my result to its members inside the app only. I can withdraw at any time.');
  String get submit => _t('ابعت للمراجعة', 'Send for review');
  String get submitted => _t('تمام! هتظهر بعد موافقة الجيم.', 'Done! It shows once the gym approves it.');
  String get failed => _t('تعذر الإرسال، حاول تاني', "Couldn't send. Try again.");
  String get withdraw => _t('سحب القصة', 'Withdraw story');
  String get withdrawn => _t('القصة اتسحبت', 'Story withdrawn');
  String get myStory => _t('قصتك', 'Your story');

  String status(SuccessStoryStatus s) => switch (s) {
        SuccessStoryStatus.pending => _t('مستنية المراجعة', 'Waiting for review'),
        SuccessStoryStatus.approved => _t('ظاهرة للأعضاء', 'Live for members'),
        SuccessStoryStatus.rejected => _t('ماتقبلتش', 'Not approved'),
        SuccessStoryStatus.withdrawn => _t('مسحوبة', 'Withdrawn'),
      };

  // Staff
  String get reviewTitle => _t('قصص النجاح', 'Success stories');
  String get reviewEmpty => _t('مفيش قصص مستنية مراجعة', 'No stories waiting for review');
  String get approve => _t('موافقة', 'Approve');
  String get reject => _t('رفض', 'Reject');
  String get approved => _t('اتوافق عليها', 'Approved');
  String get rejected => _t('اترفضت', 'Rejected');
  String get reviewHint => _t('اتأكد إن الصور لائقة ومفيهاش حد تاني قبل الموافقة.',
      'Check the photos are appropriate and show only the member before approving.');

  /// "−9 كجم في 12 أسبوع" / "−9 kg in 12 weeks"; without a weigh-in, just the weeks.
  String result(SuccessStoryModel story) {
    final kg = story.weightChangeKg;
    final weeks = story.weeks;
    if (kg == null || (mutOn(2853) ? (kg != 0) : (kg == (mutOn(2854) ? (1) : (0))))) return _t('$weeks أسبوع تمرين', '$weeks weeks of training');
    final sign = kg < (mutOn(2857) ? (1) : (0)) ? '−' : '+';
    final value = kg.abs() == kg.abs().roundToDouble() ? kg.abs().toStringAsFixed((mutOn(2859) ? (1) : (0))) : kg.abs().toStringAsFixed((mutOn(2860) ? (2) : (1)));
    return _t('$sign$value كجم في $weeks أسبوع', '$sign$value kg in $weeks weeks');
  }

  String goal(ProgressGoalType? goal) => switch (goal) {
        ProgressGoalType.loseFat => _t('تخسيس', 'Fat loss'),
        ProgressGoalType.buildMuscle => _t('بناء عضل', 'Muscle gain'),
        ProgressGoalType.generalFitness => _t('لياقة', 'Fitness'),
        null => '',
      };
}
