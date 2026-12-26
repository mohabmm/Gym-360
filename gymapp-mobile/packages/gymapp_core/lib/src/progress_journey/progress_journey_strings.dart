import 'package:intl/intl.dart';

import '../utils/arabic_counts.dart';
import 'progress_journey.dart';
import 'progress_journey_model.dart';
import 'progress_metric.dart';

/// Arabic-first labels for the progress journey (pt.progress_measurements).
class ProgressJourneyStrings {
  final bool isArabic;

  const ProgressJourneyStrings(this.isArabic);

  String _t(String ar, String en) => isArabic ? ar : en;

  String get sinceDayOne => _t('منذ اليوم الأول', 'Since day one');
  String dayOneOn(DateTime d) => _t('اليوم الأول · ${date(d)}', 'Day 1 · ${date(d)}');
  String daysAgo(Duration elapsed) => switch (elapsed.inDays) {
        0 => _t('اليوم', 'Today'),
        1 => _t('منذ يوم', '1 day ago'),
        2 => _t('منذ يومين', '2 days ago'),
        final days when days <= 10 => _t('منذ $days أيام', '$days days ago'),
        final days => _t('منذ $days يومًا', '$days days ago'),
      };

  // Home card: the change since day one, in words the member would use.

  /// "نزلت 2 كجم", or plain words with no praise when the weight went the other way ("وزنك زاد 1 كجم").
  String changeHeadline(MetricChange c) {
    final amount = value(MetricValue(c.delta.abs(), c.unit));
    final down = c.delta < 0;
    if (c.metric != ProgressMetric.weight) return '${metric(c.metric)} ${delta(c.deltaValue)}';
    if (c.delta.abs() < ProgressMetric.noChange) return _t('وزنك ثابت', 'Your weight is steady');
    if (c.tone == ChangeTone.good) return down ? _t('نزلت $amount', 'Down $amount') : _t('زدت $amount', 'Up $amount');
    return down ? _t('وزنك نزل $amount', 'Your weight went down $amount') : _t('وزنك زاد $amount', 'Your weight went up $amount');
  }

  /// "من 92 لـ 90 كجم · بدأت من 34 يوم".
  String fromToSince(MetricChange c, Duration elapsed) {
    final to = value(c.latestValue);
    final steady = c.delta.abs() < ProgressMetric.noChange;
    return [steady ? to : _t('من ${c.first.compact} لـ $to', 'From ${c.first.compact} to $to'), startedAgo(elapsed)].join(' · ');
  }

  String startedAgo(Duration elapsed) => switch (elapsed.inDays) {
        0 => _t('بدأت النهارده', 'Started today'),
        1 => _t('بدأت من ${ArabicNoun.days.of(1)}', 'Started 1 day ago'),
        final days => _t('بدأت من ${ArabicNoun.days.of(days)}', 'Started $days days ago'),
      };

  /// How far along the way the member is; before the first step, what is left of it.
  String wayDone(WayToTarget way) {
    if (way.isDone) return _t('وصلت لهدفك', 'You reached your goal');
    if (way.percent == 0) return _t('فاضل ${value(way.left)}', '${value(way.left)} to go');
    return _t('قطعت ${way.percent}٪ من الطريق', '${way.percent}% of the way');
  }

  String yourTarget(WayToTarget way) => _t('هدفك ${value(way.target)}', 'Your goal: ${value(way.target)}');

  String get start => _t('البداية', 'Start');
  String get now => _t('الآن', 'Now');
  String get change => _t('التغيير', 'Change');
  String get dayOne => _t('اليوم الأول', 'Day 1');
  String get dayOneVsNow => _t('اليوم الأول مقابل الآن', 'Day 1 vs now');
  String get trend => _t('التطور', 'Trend');
  String get checkIns => _t('سجل القياسات', 'Check-ins');
  String get selfReportedBaseline =>
      _t('البداية من قياس سجّلته بنفسك', 'Starting point is self-reported');
  String get baselineSet => _t('تم تسجيل نقطة البداية', 'Your baseline is set');
  String get baselineSetHint =>
      _t('القياس القادم سيُظهر تقدمك', 'Your next check-in shows your progress');
  String get noChange => _t('بدون تغيير', 'No change');
  String get noteLabel => _t('ملاحظة المدرب', 'Coach note');
  String get setGoal => _t('حدد هدفك', 'Set a goal');
  String get editGoal => _t('تعديل الهدف', 'Edit goal');
  String get goalTitle => _t('الهدف', 'Goal');
  String get targetWeight => _t('الوزن المستهدف (كجم)', 'Target weight (kg)');
  String get targetOptional => _t('اختياري', 'Optional');
  String get save => _t('حفظ', 'Save');
  String get invalidTarget => _t('اكتب الوزن المستهدف، من 30 لـ 250 كجم', 'Enter the target weight, 30 to 250 kg');
  /// [progress] is 0–1 of the way from day one to [target].
  String towardTarget(double progress, MetricValue target) {
    final percent = (progress * 100).round();
    final to = value(target);
    return _t('$percent٪ من الطريق إلى $to', '$percent% of the way to $to');
  }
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

  // Wins, milestones and check-in rhythm (member Progress tab).
  String get yourWins => _t('إنجازاتك منذ اليوم الأول', 'Your wins since day one');
  String get keepGoing => _t('استمر — النتائج تظهر مع الوقت', 'Keep going — results build over time');
  String checkInCount(int n) => _t('$n قياسات', n == 1 ? '1 check-in' : '$n check-ins');
  String daysOnJourney(int n) => _t('$n يوم في رحلتك', n == 1 ? '1 day in' : '$n days in');
  String targetDone(double p) => _t('${(p * 100).round()}% من الهدف', '${(p * 100).round()}% to target');
  String get checkInDue => _t('حان وقت القياس!', 'Time for your check-in!');
  String get checkInDueBody =>
      _t('القياس كل أسبوعين يوضح تقدمك الحقيقي.', 'Measuring every 2 weeks shows your real progress.');
  String nextCheckInIn(int days) =>
      _t('القياس القادم بعد $days يوم', days == 1 ? 'Next check-in tomorrow' : 'Next check-in in $days days');
  String get logNow => _t('سجّل الآن', 'Log now');
  String get clientWins => _t('إنجازات العميل منذ اليوم الأول', "Client's wins since day one");
  String get clientCheckInDue => _t('موعد قياس العميل', 'Check-in due for this client');
  String get clientCheckInDueBody =>
      _t('مر أسبوعان على آخر قياس. ذكّر العميل يسجّل قياسه من التطبيق.',
          '2 weeks since the last check-in. Remind the client to log it in their app.');

  // ---- Latest check-in + full report ----
  String get latestCheckIn => _t('آخر قياس', 'Latest check-in');
  String get newLabel => _t('جديد', 'New');
  String get viewReport => _t('عرض التقرير كاملًا', 'View full report');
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
  String improvedCount(List<MetricChange> improved) => improved.length == 1
      ? _t('قياس واحد تحسّن', '1 measurement improved')
      : _t('${improved.length} قياسات تحسّنت', '${improved.length} measurements improved');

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
        _ => metric(g.metrics.first),
      };

  String unitOf(MetricValue v) => switch (v.unit) {
        'kg' => _t('كجم', 'kg'),
        'lb' => _t('رطل', 'lb'),
        'cm' => _t('سم', 'cm'),
        'in' => _t('بوصة', 'in'),
        final other => other,
      };

  /// "95.5 kg" / "24%".
  String value(MetricValue v) => v.unit == '%' ? '${v.amount.compact}%' : '${v.amount.compact} ${unitOf(v)}';

  /// "↓ 4.2 kg" / "↑ 1 cm" / "No change".
  String delta(MetricValue change) {
    if (change.amount.abs() < ProgressMetric.noChange) return noChange;
    final arrow = change.amount < 0 ? '↓' : '↑';
    return '$arrow ${value(MetricValue(change.amount.abs(), change.unit))}';
  }

  String date(DateTime d) => DateFormat('d MMM yyyy', isArabic ? 'ar' : 'en').format(d);
  String shortDate(DateTime d) => DateFormat('d MMM', isArabic ? 'ar' : 'en').format(d);
}
