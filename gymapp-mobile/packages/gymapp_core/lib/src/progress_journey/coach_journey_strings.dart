import '../utils/arabic_counts.dart';
import 'progress_journey.dart';
import 'progress_journey_strings.dart';
import 'progress_metric.dart';

/// The progress journey worded for the coach reading about a client: the lines that speak to
/// the member as "you" in [ProgressJourneyStrings] speak about the client here.
class CoachJourneyStrings extends ProgressJourneyStrings {
  const CoachJourneyStrings(super.isArabic);

  String _t(String ar, String en) => isArabic ? ar : en;

  @override
  String changeHeadline(MetricChange c) {
    final steady = c.delta.abs() < ProgressMetric.noChange;
    if (c.metric != ProgressMetric.weight) return super.changeHeadline(c);
    if (steady) return _t('وزنه ثابت', 'Weight is steady');
    final amount = value(MetricValue(c.delta.abs(), c.unit));
    final way = c.delta < 0 ? _t('نزل', 'Down') : _t('زاد', 'Up');
    return c.tone == ChangeTone.good || !isArabic ? '$way $amount' : 'وزنه $way $amount';
  }

  @override
  String startedAgo(Duration elapsed) => switch (elapsed.inDays) {
        0 => _t('بدأ النهارده', 'Started today'),
        1 => _t('بدأ امبارح', 'Started yesterday'),
        final days => _t('بدأ من ${ArabicNoun.days.of(days)}', 'Started $days days ago'),
      };

  @override
  String wayDone(WayToTarget way) => way.isDone ? _t('وصل لهدفه', 'Goal reached') : super.wayDone(way);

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
