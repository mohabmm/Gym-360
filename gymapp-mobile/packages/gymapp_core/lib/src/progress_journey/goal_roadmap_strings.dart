import 'package:intl/intl.dart';

import '../utils/arabic_counts.dart';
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
  String headline(ProgressGoalType goal, GoalRoadmap roadmap, double? kgToTarget) {
    if (roadmap.isToday) return _onTheDay(roadmap.eventType);
    final event = _forTheEvent(roadmap);
    final kg = switch (kgToTarget) {
      null || <= 0 => null,
      final way when _isTooFar(roadmap, way) => _range(roadmap.expected!),
      final way => _kg(way),
    };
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

  static bool _isTooFar(GoalRoadmap roadmap, double? kgToTarget) =>
      roadmap.expected != null && kgToTarget != null && kgToTarget > roadmap.expected!.maxKg;

  /// "وهدفك 80 كجم نكمّله بعدها": the target the date comes too early for; null when it is in reach.
  String? restOfTheWay(GoalRoadmap roadmap, {required double? targetKg, required double? kgToTarget}) =>
      targetKg == null || !_isTooFar(roadmap, kgToTarget)
          ? null
          : _t('وهدفك ${_kg(targetKg)} كجم نكمّله بعدها', 'And on to your ${_kg(targetKg)} kg after it');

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

  /// "تقدير كابتن أحمد يوم 20 ديسمبر: نزول 7 – 11 كجم لحد 13 مارس": their numbers and their date,
  /// never counted again. The app's own estimate is for the [weeks] left.
  String expected(ExpectedResult result, int weeks, String? coachName) {
    if (result.fromCoach) return _coachSaid(result, coachName);
    final verb = _change(result);
    return _t('تقدير تلقائي بمعدل آمن: $verb ${_range(result)} كجم في ${weeksAr(weeks)}',
        'Automatic estimate at a safe rate: ${_range(result)} kg $verb in $weeks weeks');
  }

  String _coachSaid(ExpectedResult result, String? coachName) {
    final on = result.saidOn == null ? '' : _t(' يوم ${_day(result.saidOn!)}', ' on ${_day(result.saidOn!)}');
    final by = result.forDate == null ? '' : _t(' لحد ${_day(result.forDate!)}', ' by ${_day(result.forDate!)}');
    final who = _t('تقدير ${_coach(coachName)}$on', "${_coach(coachName)}'s estimate$on");
    return _t('$who: ${_change(result)} ${_range(result)} كجم$by', '$who: ${_range(result)} kg ${_change(result)}$by');
  }

  /// The member changed the goal or date: the coach's words stand as they were, about the old one.
  String beforeTheChange(ExpectedResult result, String? coachName) => _t(
        '${_coachSaid(result, coachName)}. ده كان قبل ما هدفك يتغيّر، والتغيير وصل للكابتن: اسأله عن تقديره الجديد.',
        '${_coachSaid(result, coachName)}. That was before your goal changed. Your coach was told: ask them for a new one.',
      );

  String _coach(String? name) =>
      name == null || name.isEmpty ? _t('الكابتن', 'Your coach') : _t('كابتن $name', 'Coach $name');

  String _change(ExpectedResult result) => result.isGain ? _t('زيادة', 'gain') : _t('نزول', 'loss');

  String _day(DateTime day) => DateFormat('d MMMM', isArabic ? 'ar' : 'en').format(day.toLocal());

  static String _range(ExpectedResult result) => result.minKg == result.maxKg
      ? _kg(result.maxKg)
      : '${_kg(result.minKg)} – ${_kg(result.maxKg)}';

  /// "أسبوع" / "أسبوعين" / "9 أسابيع" / "14 أسبوع".
  static String weeksAr(int n) {
    if (n == 1) return 'أسبوع';
    if (n == 2) return 'أسبوعين';
    return n >= 3 && n <= 10 ? '$n أسابيع' : '$n أسبوع';
  }

  static String _kg(double kg) => kg == kg.roundToDouble() ? kg.toStringAsFixed(0) : kg.toStringAsFixed(1);
}
