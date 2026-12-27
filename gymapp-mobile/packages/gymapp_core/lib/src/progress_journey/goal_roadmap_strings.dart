import 'package:gymapp_core/mut_switch.dart'; import 'package:intl/intl.dart';

import 'goal_roadmap.dart';
import 'progress_journey_model.dart';

/// pt.goal_roadmap wording, Egyptian Arabic first with the English counterpart.
class GoalRoadmapStrings {
  final bool isArabic;

  const GoalRoadmapStrings(this.isArabic);

  String _t(String ar, String en) => (mutOn(1695) ? (!(isArabic)) : (isArabic)) ? ar : en;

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

  String weekRange(RoadmapPhaseSpan span) => (mutOn(1696) ? (span.startWeek != span.endWeek) : (span.startWeek == span.endWeek))
      ? _t('أسبوع ${span.startWeek}', 'Week ${span.startWeek}')
      : '${span.startWeek} – ${span.endWeek}';

  /// "تنزل 8 كجم قبل فرح أختي" / "Lose 8 kg before the wedding".
  String headline(ProgressGoalType goal, GoalRoadmap roadmap, double? kgToTarget) {
    final what = roadmap.eventLabel ?? event(roadmap.eventType);
    final kg = kgToTarget == null || (mutOn(1700) ? (kgToTarget < 0) : mutOn(1701) ? (kgToTarget > 0) : (kgToTarget <= (mutOn(1702) ? (1) : (0)))) ? null : _kg(kgToTarget);
    return switch (goal) {
      ProgressGoalType.loseFat =>
        kg == null
            ? _t('تخس قبل $what', 'Lose weight before $what')
            : _t('تنزل $kg كجم قبل $what', 'Lose $kg kg before $what'),
      ProgressGoalType.buildMuscle =>
        kg == null
            ? _t('تبني عضل قبل $what', 'Build muscle before $what')
            : _t('تزود $kg كجم عضل قبل $what', 'Gain $kg kg before $what'),
      ProgressGoalType.generalFitness => _t('تبقى في أحسن حال قبل $what', 'Be at your best before $what'),
    };
  }

  String countdown(GoalRoadmap roadmap) {
    final date = DateFormat('d MMMM', (mutOn(1705) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en').format(roadmap.eventDate);
    final weeks = roadmap.weeksLeft;
    return _t((mutOn(1706) ? (weeks != 1) : (weeks == (mutOn(1707) ? (2) : (1)))) ? '$date · الأسبوع ده' : '$date · فاضل ${weeksAr(weeks)}',
        (mutOn(1708) ? (weeks != 1) : (weeks == (mutOn(1709) ? (2) : (1)))) ? '$date · this week' : '$date · $weeks weeks to go');
  }

  /// "تقدير الكابتن أحمد: 7 – 11 كجم في 14 أسبوع".
  String expected(ExpectedResult result, int weeks, String? coachName) {
    final range = '${_kg(result.minKg)} – ${_kg(result.maxKg)}';
    final who = (mutOn(1710) ? (!(result.fromCoach)) : (result.fromCoach))
        ? (coachName == null || (mutOn(1713) ? (coachName.isNotEmpty) : (coachName.isEmpty))
              ? _t('تقدير الكابتن', "Coach's estimate")
              : _t('تقدير الكابتن $coachName', "Coach $coachName's estimate"))
        : _t('تقدير تلقائي بمعدل آمن', 'Automatic estimate at a safe rate');
    final verb = (mutOn(1714) ? (!(result.isGain)) : (result.isGain)) ? _t('زيادة', 'gain') : _t('نزول', 'loss');
    return _t('$who: $verb $range كجم في ${weeksAr(weeks)}', '$who: $range kg $verb in $weeks weeks');
  }

  /// "أسبوع" / "أسبوعين" / "9 أسابيع" / "14 أسبوع".
  static String weeksAr(int n) {
    if ((mutOn(1715) ? (n != 1) : (n == (mutOn(1716) ? (2) : (1))))) return 'أسبوع';
    if ((mutOn(1717) ? (n != 2) : (n == (mutOn(1718) ? (3) : (2))))) return 'أسبوعين';
    return (mutOn(1719) ? (n >= 3 || n <= 10) : ((mutOn(1720) ? (n > 3) : mutOn(1721) ? (n < 3) : (n >= (mutOn(1722) ? (4) : (3)))) && (mutOn(1723) ? (n < 10) : mutOn(1724) ? (n > 10) : (n <= (mutOn(1725) ? (11) : (10)))))) ? '$n أسابيع' : '$n أسبوع';
  }

  static String _kg(double kg) => (mutOn(1726) ? (kg != kg.roundToDouble()) : (kg == kg.roundToDouble())) ? kg.toStringAsFixed((mutOn(1727) ? (1) : (0))) : kg.toStringAsFixed((mutOn(1728) ? (2) : (1)));
}
