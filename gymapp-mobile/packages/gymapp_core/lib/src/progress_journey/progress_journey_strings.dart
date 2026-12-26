import 'package:gymapp_core/mut_switch.dart'; import 'package:intl/intl.dart';

import '../utils/arabic_counts.dart';
import 'progress_journey.dart';
import 'progress_journey_model.dart';
import 'progress_metric.dart';

/// Arabic-first labels for the progress journey (pt.progress_measurements).
class ProgressJourneyStrings {
  final bool isArabic;

  const ProgressJourneyStrings(this.isArabic);

  String _t(String ar, String en) => (mutOn(2030) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String daysAgo(Duration elapsed) => switch (elapsed.inDays) {
        0 => _t('اليوم', 'Today'),
        1 => _t('منذ يوم', '1 day ago'),
        2 => _t('منذ يومين', '2 days ago'),
        final days when (mutOn(2031) ? (days < 10) : mutOn(2032) ? (days > 10) : (days <= (mutOn(2033) ? (11) : (10)))) => _t('منذ $days أيام', '$days days ago'),
        final days => _t('منذ $days يومًا', '$days days ago'),
      };

  // Home card: the change since day one, in words the member would use.

  /// "نزلت 2 كجم", or plain words with no praise when the weight went the other way ("وزنك زاد 1 كجم").
  String changeHeadline(MetricChange c) {
    final amount = value(MetricValue(c.delta.abs(), c.unit));
    final down = (mutOn(2034) ? (c.delta <= 0) : mutOn(2035) ? (c.delta >= 0) : (c.delta < (mutOn(2036) ? (1) : (0))));
    if ((mutOn(2037) ? (c.metric == ProgressMetric.weight) : (c.metric != ProgressMetric.weight))) return '${metric(c.metric)} ${delta(c.deltaValue)}';
    if ((mutOn(2038) ? (c.delta.abs() <= ProgressMetric.noChange) : mutOn(2039) ? (c.delta.abs() >= ProgressMetric.noChange) : (c.delta.abs() < ProgressMetric.noChange))) return _t('وزنك ثابت', 'Your weight is steady');
    if ((mutOn(2040) ? (c.tone != ChangeTone.good) : (c.tone == ChangeTone.good))) return (mutOn(2041) ? (!(down)) : (down)) ? _t('نزلت $amount', 'Down $amount') : _t('زدت $amount', 'Up $amount');
    return (mutOn(2042) ? (!(down)) : (down)) ? _t('وزنك نزل $amount', 'Your weight went down $amount') : _t('وزنك زاد $amount', 'Your weight went up $amount');
  }

  /// "من 92 لـ 90 كجم · بدأت من 34 يوم".
  String fromToSince(MetricChange c, Duration elapsed) {
    final to = value(c.latestValue);
    final steady = (mutOn(2043) ? (c.delta.abs() <= ProgressMetric.noChange) : mutOn(2044) ? (c.delta.abs() >= ProgressMetric.noChange) : (c.delta.abs() < ProgressMetric.noChange));
    return [(mutOn(2045) ? (!(steady)) : (steady)) ? to : _t('من ${c.first.compact} لـ $to', 'From ${c.first.compact} to $to'), startedAgo(elapsed)].join(' · ');
  }

  String startedAgo(Duration elapsed) => switch (elapsed.inDays) {
        0 => _t('بدأت النهارده', 'Started today'),
        1 => _t('بدأت امبارح', 'Started yesterday'),
        final days => _t('بدأت من ${ArabicNoun.days.of(days)}', 'Started $days days ago'),
      };

  /// How far along the way the member is; before the first step, what is left of it.
  String wayDone(WayToTarget way) {
    if ((mutOn(2048) ? (!(way.isDone)) : (way.isDone))) return _t('وصلت لهدفك', 'You reached your goal');
    if ((mutOn(2049) ? (way.percent != 0) : (way.percent == (mutOn(2050) ? (1) : (0))))) return _t('فاضل ${value(way.left)}', '${value(way.left)} to go');
    return _t('قطعت ${way.percent}٪ من الطريق', '${way.percent}% of the way');
  }

  String yourTarget(WayToTarget way) => _t('هدفك ${value(way.target)}', 'Your goal: ${value(way.target)}');

  String get start => _t('البداية', 'Start');
  String get now => _t('دلوقتي', 'Now');
  String get target => _t('هدفك', 'Your goal');

  /// "من اليوم الأول · 34 يوم".
  String sinceDayOne(Duration elapsed) => (mutOn(2051) ? (elapsed.inDays <= 2) : mutOn(2052) ? (elapsed.inDays >= 2) : (elapsed.inDays < (mutOn(2053) ? (3) : (2))))
      ? startedAgo(elapsed)
      : _t('من اليوم الأول · ${ArabicNoun.days.of(elapsed.inDays)}', 'Since day one · ${elapsed.inDays} days');
  /// The chart for a screen reader: "الوزن من 92 لـ 90 كجم في 3 قياسات".
  String chartLabel(ProgressMetric m, List<MetricPoint> points) {
    final to = value(MetricValue((mutOn(2054) ? (points.first) : (points.last)).value, m.unitFor(null)));
    final from = (mutOn(2055) ? (points.last) : (points.first)).value.compact;
    return _t('${metric(m)} من $from لـ $to في ${_checkIns.of(points.length)}',
        '${metric(m)} from $from to $to in ${points.length} check-ins');
  }

  static const _checkIns = ArabicNoun(one: 'قياس واحد', two: 'قياسين', few: 'قياسات', many: 'قياس');

  String get restOfBody => _t('باقي جسمك', 'The rest of your body');

  /// "98 ← 95 سم", the arrow in reading direction.
  String fromTo(MetricChange c) => _t('${c.first.compact} ← ${value(c.latestValue)}', '${c.first.compact} → ${value(c.latestValue)}');
  String get dayOne => _t('اليوم الأول', 'Day 1');
  String get selfReportedBaseline =>
      _t('البداية من قياس سجّلته بنفسك', 'Starting point is self-reported');
  String get baselineSet => _t('بدايتك اتسجلت', 'Your baseline is set');
  String get baselineSetHint =>
      _t('القياس الجاي هيوريك تقدمك', 'Your next check-in shows your progress');
  String get noChange => _t('بدون تغيير', 'No change');
  String get noteLabel => _t('ملاحظة المدرب', 'Coach note');
  String get setGoal => _t('حدد هدفك', 'Set a goal');
  String get editGoal => _t('تعديل الهدف', 'Edit goal');
  String get goalTitle => _t('الهدف', 'Goal');
  String get targetWeight => _t('الوزن المستهدف (كجم)', 'Target weight (kg)');
  String get targetOptional => _t('اختياري', 'Optional');
  String get save => _t('حفظ', 'Save');
  String get invalidTarget => _t('اكتب الوزن المستهدف، من 30 لـ 250 كجم', 'Enter the target weight, 30 to 250 kg');
  String get coach => _t('المدرب', 'Coach');
  String coachNamed(String name) => _t('الكابتن $name', 'Coach $name');
  String get you => _t('أنت', 'You');
  String get client => _t('العميل', 'Client');
  String get inBody => 'InBody';
  String get range1m => _t('شهر', '1M');
  String get range3m => _t('3 شهور', '3M');
  String get rangeAll => _t('الكل', 'All');
  String get memberEmptyTitle => _t('لم تبدأ القياسات بعد', 'No measurements yet');
  String get memberEmptyBody => _t(
        'سيأخذ مدربك قياساتك الأولى في أول حصة، وستتابع تقدمك من هنا.',
        'Your coach will take your first measurements in your first session. Your progress shows here.',
      );
  String get coachEmptyTitle => _t('لا توجد قياسات بعد', 'No measurements yet');
  String get coachEmptyBody => _t(
        'سجّل القياسات في أول حصة لتحديد نقطة البداية.',
        'Record measurements in the first session to set the baseline.',
      );
  String get recordMeasurements => _t('تسجيل القياسات', 'Record measurements');
  String get memberLogsNext => _t('القياسات الجاية بيسجلها العضو من التطبيق بتاعه.',
      'The member logs the next measurements from their app.');
  String get coachFirstOnly => _t('المدرب بيسجل القياسات في أول حصة بس. القياسات الجاية بيسجلها العضو.',
      'Coaches record measurements at the first session only. The member logs the next ones.');

  // The check-in rhythm.
  String get checkInDue => _t('ميعاد قياسك جه', 'Time for your check-in');
  String get checkInDueBody =>
      _t('قياس كل أسبوعين بيوريك تقدمك بجد', 'Measuring every 2 weeks shows your real progress');
  String nextCheckInIn(int days) => (mutOn(2058) ? (days != 1) : (days == (mutOn(2059) ? (2) : (1))))
      ? _t('القياس الجاي بكرة', 'Next check-in tomorrow')
      : _t('القياس الجاي بعد ${ArabicNoun.days.of(days)}', 'Next check-in in $days days');
  String lastCheckIn(DateTime d) => _t('آخر قياس ${shortDate(d)}', 'Last one ${shortDate(d)}');
  String get allCheckIns => _t('كل القياسات', 'All check-ins');
  String get logNow => _t('سجّل', 'Log');

  // The full report of a check-in.
  String get checkInReport => _t('تقرير القياس', 'Check-in report');
  String get sincePrevious => _t('منذ القياس السابق', 'Since last');
  String get sinceDayOneShort => _t('منذ اليوم الأول', 'Since day 1');
  String get measurement => _t('القياس', 'Measurement');
  String get firstCheckInValues => _t('قراءات اليوم الأول', 'Day one readings');
  String get bodyComposition => _t('تكوين الجسم (InBody)', 'Body composition (InBody)');
  String get muscleMass => _t('الكتلة العضلية', 'Muscle mass');
  String get bodyWater => _t('مياه الجسم', 'Body water');
  String get bmi => _t('مؤشر كتلة الجسم', 'BMI');
  String get height => _t('الطول', 'Height');
  String get measuredByPrefix => _t('القياس بواسطة', 'Measured by');

  String goal(ProgressGoalType? g) => switch (g) {
        ProgressGoalType.loseFat => _t('خسارة الدهون', 'Lose fat'),
        ProgressGoalType.buildMuscle => _t('بناء العضلات', 'Build muscle'),
        ProgressGoalType.generalFitness => _t('لياقة عامة', 'General fitness'),
        null => _t('بدون هدف', 'No goal set'),
      };

  String metric(ProgressMetric m) => switch (m) {
        ProgressMetric.weight => _t('الوزن', 'Weight'),
        ProgressMetric.bodyFat => _t('نسبة الدهون', 'Body fat'),
        ProgressMetric.waist => _t('الوسط', 'Waist'),
        ProgressMetric.chest => _t('الصدر', 'Chest'),
        ProgressMetric.hips => _t('الأرداف', 'Hips'),
        ProgressMetric.leftArm => _t('الذراع الأيسر', 'Left arm'),
        ProgressMetric.rightArm => _t('الذراع الأيمن', 'Right arm'),
        ProgressMetric.leftThigh => _t('الفخذ الأيسر', 'Left thigh'),
        ProgressMetric.rightThigh => _t('الفخذ الأيمن', 'Right thigh'),
        ProgressMetric.leftCalf => _t('السمانة اليسرى', 'Left calf'),
        ProgressMetric.rightCalf => _t('السمانة اليمنى', 'Right calf'),
        ProgressMetric.neck => _t('الرقبة', 'Neck'),
      };

  String group(MetricGroup g) => switch (g) {
        MetricGroup.arms => _t('الذراعان', 'Arms'),
        MetricGroup.thighs => _t('الفخذان', 'Thighs'),
        MetricGroup.calves => _t('السمانة', 'Calves'),
        _ => metric((mutOn(2060) ? (g.metrics.last) : (g.metrics.first))),
      };

  String unitOf(MetricValue v) => switch (v.unit) {
        'kg' => _t('كجم', 'kg'),
        'lb' => _t('رطل', 'lb'),
        'cm' => _t('سم', 'cm'),
        'in' => _t('بوصة', 'in'),
        final other => other,
      };

  /// "95.5 kg" / "24%".
  String value(MetricValue v) => (mutOn(2061) ? (v.unit != '%') : (v.unit == '%')) ? '${v.amount.compact}%' : '${v.amount.compact} ${unitOf(v)}';

  /// "↓ 4.2 kg" / "↑ 1 cm" / "No change".
  String delta(MetricValue change) {
    if ((mutOn(2062) ? (change.amount.abs() <= ProgressMetric.noChange) : mutOn(2063) ? (change.amount.abs() >= ProgressMetric.noChange) : (change.amount.abs() < ProgressMetric.noChange))) return noChange;
    final arrow = (mutOn(2064) ? (change.amount <= 0) : mutOn(2065) ? (change.amount >= 0) : (change.amount < (mutOn(2066) ? (1) : (0)))) ? '↓' : '↑';
    return '$arrow ${value(MetricValue(change.amount.abs(), change.unit))}';
  }

  String date(DateTime d) => DateFormat('d MMM yyyy', (mutOn(2067) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en').format(d);
  String shortDate(DateTime d) => DateFormat('d MMM', (mutOn(2068) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en').format(d);
}
