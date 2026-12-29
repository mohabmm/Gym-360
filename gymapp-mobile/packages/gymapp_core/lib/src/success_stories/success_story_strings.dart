import 'package:intl/intl.dart';

import '../progress_journey/progress_journey_model.dart';
import '../utils/arabic_counts.dart';
import 'success_story.dart';

/// pt.success_stories wording, Egyptian Arabic first with the English counterpart.
class SuccessStoryStrings {
  final bool isArabic;

  const SuccessStoryStrings(this.isArabic);

  String _t(String ar, String en) => isArabic ? ar : en;

  String get peopleLikeYou => _t('ناس زيك في الجيم', 'People like you at this gym');
  String get sameCoach => _t('نفس الكابتن', 'Same coach');
  String get before => _t('قبل', 'Before');
  String get after => _t('بعد', 'After');
  String get anonymousMember => _t('عضو في الجيم', 'A gym member');

  String get shareTitle => _t('شارك قصتك', 'Share your story');
  String get shareIntro => _t('اختار صورة «قبل» وصورة «بعد». الجيم هيراجعهم قبل ما يظهروا لأعضاء تانيين.',
      'Pick a "before" and an "after" photo. The gym reviews them before other members see them.');
  String get wrongWayRound => _t('الصورة اللي في «قبل» أحدث من اللي في «بعد».', 'The "before" photo is newer than the "after" one.');
  String get swap => _t('بدّلهم', 'Swap them');
  String get pickBefore => _t('اختار صورة قبل', 'Pick the before photo');
  String get pickAfter => _t('اختار صورة بعد', 'Pick the after photo');

  /// How many of the two photos are still missing.
  String photosToGo(int count) => count == 1
      ? _t('فاضل صورة واحدة', 'One photo to go')
      : _t('فاضل صورتين: «قبل» و«بعد»', 'You need two photos: before and after');
  String get addBefore => _t('ضيف صورة «قبل»', 'Add the before photo');
  String get addAfter => _t('ضيف صورة «بعد»', 'Add the after photo');
  String get addHint => _t('ينفع صورة قديمة من موبايلك.', 'An old photo from your phone is fine.');
  String get addAnother => _t('ضيف صورة تانية', 'Add another photo');
  String get whoSees => _t('محدش بيشوف صورك غير لما تبعتها. إدارة الجيم بتراجعها الأول، وبعد الموافقة تظهر للأعضاء.',
      'Nobody sees your photos until you send them. The gym reviews them first, then members see them.');
  String get lastRejected => _t('الجيم ماوافقش على قصتك اللي فاتت. تقدر تبعت غيرها.',
      "The gym didn't approve your last story. You can send another one.");
  String get anonymous => _t('من غير اسمي', 'Hide my name');
  String get anonymousHint => _t('الأعضاء هيشوفوا "عضو في الجيم" بدل اسمك. إدارة الجيم بس اللي عارفة إنها قصتك.',
      'Members see "A gym member" instead of your name. Only the gym knows it is you.');
  String get consent => _t(
      'أوافق إن الجيم يعرض الصورتين ونتيجتي لأعضاء الجيم داخل التطبيق بس. أقدر أسحبها في أي وقت.',
      'I agree the gym may show these two photos and my result to its members inside the app only. I can withdraw at any time.');
  String get submit => _t('ابعت للمراجعة', 'Send for review');
  String get submitted => _t('تمام! هتظهر بعد موافقة الجيم.', 'Done! It shows once the gym approves it.');
  String get failed => _t('تعذر الإرسال، حاول تاني', "Couldn't send. Try again.");
  String get withdraw => _t('سحب القصة', 'Withdraw story');
  String get withdrawFailed => _t('القصة ماتسحبتش. جرّب تاني.', "The story was not withdrawn. Try again.");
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
  String get rejectQuestion => _t('مش هننشر القصة دي؟', "Don't show this story?");
  String get rejectExplained => _t('مش هتظهر للأعضاء، وصاحب القصة هيوصله إشعار بكده.',
      'Members will not see it, and whoever shared it is told.');
  String get shownNow => _t('ظاهرة للأعضاء دلوقتي', 'Members see these now');
  String get shownNotLoaded => _t('ماقدرناش نحمّل القصص الظاهرة', 'Could not load the stories members see');
  String get takeDown => _t('شيلها من العرض', 'Take down');
  String get takeDownQuestion => _t('نشيل القصة دي من العرض؟', 'Take this story down?');
  String get takeDownExplained => _t('الأعضاء مش هيشوفوها من دلوقتي، وصاحب القصة هيوصله إشعار بكده.',
      'Members stop seeing it at once, and whoever shared it is told.');
  String get takenDown => _t('القصة اتشالت من العرض', 'The story was taken down');
  String get reasonLabel => _t('السبب (اختياري، وهيتقري عند صاحب القصة)', 'Reason (optional, they will read it)');
  String get reviewHint => _t('اتأكد إن الصور لائقة ومفيهاش حد تاني قبل الموافقة.',
      'Check the photos are appropriate and show only the member before approving.');

  /// "معاكم من 28 ديسمبر 2026 · حصة واحدة": how much of it happened here. Null when the server is older.
  String? timeHere(SuccessStoryModel story) {
    final since = story.withGymSince;
    final sessions = story.sessionsTaken;
    if (since == null || sessions == null) return null;
    final day = DateFormat('d MMMM y', isArabic ? 'ar' : 'en').format(since);
    final taken = sessions == 0
        ? _t('من غير حصص لسه', 'no sessions yet')
        : _t(sessionsAr(sessions), sessions == 1 ? '1 session' : '$sessions sessions');
    return _t('في الجيم من $day · $taken', 'At the gym since $day · $taken');
  }

  /// "−9 كجم في 12 أسبوع" / "−9 kg in 12 weeks"; just the weight or just the weeks when only one
  /// is known. Photos less than a week apart have no weeks to show.
  String result(SuccessStoryModel story) {
    final weight = _weight(story.weightChangeKg);
    if (story.weeks <= 0) return weight;
    final weeks = _t(ArabicNoun.weeks.of(story.weeks), story.weeks == 1 ? '1 week' : '${story.weeks} weeks');
    return weight.isEmpty ? _t('$weeks تمرين', '$weeks of training') : _t('$weight في $weeks', '$weight in $weeks');
  }

  String _weight(double? kg) {
    if (kg == null || kg == 0) return '';
    final value = kg.abs() == kg.abs().roundToDouble() ? kg.abs().toStringAsFixed(0) : kg.abs().toStringAsFixed(1);
    return _t('${kg < 0 ? '−' : '+'}$value كجم', '${kg < 0 ? '−' : '+'}$value kg');
  }

  String goal(ProgressGoalType? goal) => switch (goal) {
        ProgressGoalType.loseFat => _t('تخسيس', 'Fat loss'),
        ProgressGoalType.buildMuscle => _t('بناء عضل', 'Muscle gain'),
        ProgressGoalType.generalFitness => _t('لياقة', 'Fitness'),
        null => '',
      };
}
