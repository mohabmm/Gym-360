import 'package:intl/intl.dart';

import '../utils/arabic_counts.dart';
import 'coach_estimate.dart';
import 'goal_roadmap.dart';
import 'progress_journey_model.dart';

/// pt.goal_roadmap wording, Egyptian Arabic first with the English counterpart.
class GoalRoadmapStrings {
  final bool isArabic;

  const GoalRoadmapStrings(this.isArabic);

  String _t(String ar, String en) => isArabic ? ar : en;

  String get title => _t('هدفك ومعادك', 'Your goal & date');
  String get setDateTitle => _t('عندك معاد؟', 'Training for a date?');
  String get setDateBody => _t(
    'فرح، صيف، رمضان… حدد المعاد ونمشي على خطة بالأسابيع.',
    'A wedding, summer, Ramadan… set the date and follow a week-by-week plan.',
  );
  String get setDate => _t('حدد المعاد', 'Set the date');
  String get editDate => _t('تعديل', 'Edit');
  String get eventSection => _t('المعاد (اختياري)', 'The date (optional)');
  String get noEvent => _t('من غير معاد', 'No date');
  String get pickDate => _t('اختار التاريخ', 'Pick the date');
  String get eventLabel => _t('اسم المناسبة (اختياري)', 'Occasion name (optional)');
  String get eventDateRequired => _t('اختار تاريخ المعاد', 'Pick the date');
  String get expectedSection => _t('النتيجة المتوقعة لحد المعاد (كجم)', 'Expected result by the date (kg)');
  String get expectedMin => _t('من', 'From');
  String get expectedMax => _t('إلى', 'To');
  String get expectedHint =>
      _t('سيبها فاضية وهيظهر للعضو تقدير تلقائي آمن.', 'Leave empty and the member sees a safe automatic estimate.');
  String get invalidRange =>
      _t('اكتب رقمين من 0.5 لـ 50، الأول أصغر', 'Enter two numbers from 0.5 to 50, smallest first');
  String get continueCta => _t('شوف خطة الكابتن والباقات', "See the coach's plan & packages");
  String get lockedHint => _t('باقي الأسابيع بتتفتح مع الباقة', 'The other weeks open with a package');
  String get noPromise => _t('ده تقدير، مش وعد.', 'An estimate, not a promise.');

  String event(GoalEventType type) => switch (type) {
    GoalEventType.wedding => _t('فرح', 'Wedding'),
    GoalEventType.summer => _t('الصيف', 'Summer'),
    GoalEventType.ramadan => _t('رمضان', 'Ramadan'),
    GoalEventType.health => _t('نصيحة دكتور', "Doctor's advice"),
    GoalEventType.other => _t('مناسبة تانية', 'Something else'),
  };

  String phase(RoadmapPhase phase) => switch (phase) {
    RoadmapPhase.trial => _t('التجربة', 'Trial'),
    RoadmapPhase.foundation => _t('تأسيس', 'Foundation'),
    RoadmapPhase.main => _t('الشغل الأساسي', 'Main work'),
    RoadmapPhase.finish => _t('الشكل النهائي', 'Final shape'),
  };

  String weekRange(RoadmapPhaseSpan span) => span.startWeek == span.endWeek
      ? _t('أسبوع ${span.startWeek}', 'Week ${span.startWeek}')
      : '${span.startWeek} – ${span.endWeek}';

  /// The occasion at the end of the sentence: "قبل فرح أختي", or by its kind when it has no name.
  String _forTheEvent(GoalRoadmap roadmap) {
    final name = roadmap.eventLabel;
    if (name != null) return _t('قبل $name', 'before $name');
    return switch (roadmap.eventType) {
      GoalEventType.wedding => _t('قبل الفرح', 'before the wedding'),
      GoalEventType.summer => _t('قبل الصيف', 'before the summer'),
      GoalEventType.ramadan => _t('قبل رمضان', 'before Ramadan'),
      GoalEventType.health => _t('بنصيحة دكتور', "on a doctor's advice"),
      GoalEventType.other => _t('قبل المناسبة', 'before the occasion'),
    };
  }

  /// On the day itself. Congratulations are for a celebration.
  String _onTheDay(GoalEventType type) => switch (type) {
    GoalEventType.health => _t('النهارده معادك. كمّل مع الكابتن، صحتك تستاهل.', 'Today is your date. Keep going with your coach: your health is worth it.'),
    GoalEventType.ramadan => _t('رمضان كريم! كمّل مع الكابتن على اللي وصلتله.', 'Ramadan Kareem! Keep going with your coach from where you are.'),
    GoalEventType.wedding ||
    GoalEventType.summer ||
    GoalEventType.other => _t('يومك جه! مبروك على كل اللي وصلتله', 'Your day is here! Well done for all you reached'),
  };

  /// "تنزل 8 كجم قبل فرح أختي" / "Lose 8 kg before the wedding". When the target is further than
  /// what is expected by the date, the headline says what is expected and [restOfTheWay] the rest.
  String headline(ProgressGoalType goal, GoalRoadmap roadmap, WayToGo way) {
    if (roadmap.isToday) return _onTheDay(roadmap.eventType);
    final event = _forTheEvent(roadmap);
    final kg = way.isBeyond(roadmap) ? roadmap.expected!.range : way.kilos;
    return switch (goal) {
      ProgressGoalType.loseFat =>
        kg == null
            ? _t('تخس $event', 'Lose weight $event')
            : _t('تنزل $kg كجم $event', 'Lose $kg kg $event'),
      ProgressGoalType.buildMuscle =>
        kg == null
            ? _t('تبني عضل $event', 'Build muscle $event')
            : _t('تزود $kg كجم عضل $event', 'Gain $kg kg $event'),
      ProgressGoalType.generalFitness => _t('تبقى في أحسن حال $event', 'Be at your best $event'),
    };
  }

  /// "وهدفك 80 كجم نكمّله بعدها": the target the date comes too early for; null when it is in reach.
  String? restOfTheWay(GoalRoadmap roadmap, WayToGo way) => way.target == null || !way.isBeyond(roadmap)
      ? null
      : _t('وهدفك ${way.target} كجم نكمّله بعدها', 'And on to your ${way.target} kg after it');

  String countdown(GoalRoadmap roadmap) =>
      '${DateFormat('d MMMM', isArabic ? 'ar' : 'en').format(roadmap.eventDate)} · ${_left(roadmap)}';

  /// Weeks while it is far, days in the last week.
  String _left(GoalRoadmap roadmap) => switch ((roadmap.daysLeft, roadmap.weeksLeft)) {
    (0, _) => _t('النهارده', 'today'),
    (1, _) => _t('بكرة', 'tomorrow'),
    (final int days, 1) => _t('فاضل ${ArabicNoun.days.of(days)}', '$days days to go'),
    (_, 1) => _t('الأسبوع ده', 'this week'),
    (_, final weeks) => _t('فاضل ${weeksAr(weeks)}', '$weeks weeks to go'),
  };

  /// "أسبوع" / "أسبوعين" / "9 أسابيع" / "14 أسبوع".
  static String weeksAr(int n) {
    if (n == 1) return 'أسبوع';
    if (n == 2) return 'أسبوعين';
    return n >= 3 && n <= 10 ? '$n أسابيع' : '$n أسبوع';
  }
}
