import 'progress_journey_strings.dart';

/// The progress journey worded for the coach reading about a client: the lines that speak to
/// the member as "you" in [ProgressJourneyStrings] speak about the client here.
class CoachJourneyStrings extends ProgressJourneyStrings {
  const CoachJourneyStrings(super.isArabic);

  String _t(String ar, String en) => isArabic ? ar : en;

  @override
  String get selfReportedBaseline => _t('البداية من قياس سجّله العميل بنفسه', 'Starting point is self-reported');
  @override
  String get baselineSet => _t('تم تسجيل نقطة البداية', 'Baseline is set');
  @override
  String get baselineSetHint =>
      _t('القياس القادم سيُظهر تقدم العميل', "The next check-in shows the client's progress");
  @override
  String get setGoal => _t('حدد الهدف', 'Set a goal');
  @override
  String get keepGoing => _t('لا يوجد تحسن في القياسات بعد، النتائج تظهر مع الوقت',
      'No improvement in the measurements yet, results build over time');
  @override
  String daysOnJourney(int n) => _t('$n يوم من البداية', n == 1 ? '1 day in' : '$n days in');
}
