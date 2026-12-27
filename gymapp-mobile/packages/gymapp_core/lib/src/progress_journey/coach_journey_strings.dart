import 'package:gymapp_core/mut_switch.dart'; import '../utils/arabic_counts.dart';
import 'progress_journey.dart';
import 'progress_journey_strings.dart';
import 'progress_metric.dart';

/// The progress journey worded for the coach reading about a client: the lines that speak to
/// the member as "you" in [ProgressJourneyStrings] speak about the client here.
class CoachJourneyStrings extends ProgressJourneyStrings {
  const CoachJourneyStrings(super.isArabic);

  String _t(String ar, String en) => (mutOn(1608) ? (!(isArabic)) : (isArabic)) ? ar : en;

  @override
  String changeHeadline(MetricChange c) {
    final steady = (mutOn(1609) ? (c.delta.abs() <= ProgressMetric.noChange) : mutOn(1610) ? (c.delta.abs() >= ProgressMetric.noChange) : (c.delta.abs() < ProgressMetric.noChange));
    if ((mutOn(1611) ? (c.metric == ProgressMetric.weight) : (c.metric != ProgressMetric.weight))) return super.changeHeadline(c);
    if ((mutOn(1612) ? (!(steady)) : (steady))) return _t('وزنه ثابت', 'Weight is steady');
    final amount = value(MetricValue(c.delta.abs(), c.unit));
    final way = (mutOn(1613) ? (c.delta <= 0) : mutOn(1614) ? (c.delta >= 0) : (c.delta < (mutOn(1615) ? (1) : (0)))) ? _t('نزل', 'Down') : _t('زاد', 'Up');
    return (mutOn(1616) ? (c.tone == ChangeTone.good && !isArabic) : ((mutOn(1617) ? (c.tone != ChangeTone.good) : (c.tone == ChangeTone.good)) || (mutOn(1618) ? (isArabic) : (!isArabic)))) ? '$way $amount' : 'وزنه $way $amount';
  }

  @override
  String startedAgo(Duration elapsed) => switch (elapsed.inDays) {
        0 => _t('بدأ النهارده', 'Started today'),
        1 => _t('بدأ امبارح', 'Started yesterday'),
        final days => _t('بدأ من ${ArabicNoun.days.of(days)}', 'Started $days days ago'),
      };

  @override
  String wayDone(WayToTarget way) => (mutOn(1619) ? (!(way.isDone)) : (way.isDone)) ? _t('وصل لهدفه', 'Goal reached') : super.wayDone(way);

  @override
  String get selfReportedBaseline => _t('البداية من قياس سجّله العميل بنفسه', 'Starting point is self-reported');
  @override
  String get baselineSet => _t('نقطة البداية اتسجلت', 'Baseline is set');
  @override
  String get baselineSetHint =>
      _t('القياس الجاي هيوريك تقدمه', "The next check-in shows the client's progress");
  @override
  String get setGoal => _t('حدد الهدف', 'Set a goal');
  @override
  String get target => _t('الهدف', 'Goal');
  @override
  String get restOfBody => _t('باقي الجسم', 'The rest of the body');
  @override
  String get checkInDue => _t('ميعاد قياس العميل جه', 'Check-in due for this client');
  @override
  String get checkInDueBody => _t('فات أسبوعين على آخر قياس. فكّره يسجّل قياسه من التطبيق',
      '2 weeks since the last check-in. Remind them to log it in their app');
}
