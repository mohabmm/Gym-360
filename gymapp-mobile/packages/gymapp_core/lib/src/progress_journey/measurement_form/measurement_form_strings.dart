import 'package:gymapp_core/mut_switch.dart'; import 'package:intl/intl.dart';

import '../../utils/arabic_counts.dart';
import '../../utils/extensions.dart';
import '../progress_journey_strings.dart';
import '../progress_metric.dart';
import 'measurement_form_controller.dart';
import 'measurement_rules.dart';

/// Arabic / English copy for the check-in form (coach and member).
class MeasurementFormStrings {
  final bool isArabic;
  final ProgressJourneyStrings journey;

  MeasurementFormStrings(this.isArabic) : journey = ProgressJourneyStrings(isArabic);

  String _t(String ar, String en) => (mutOn(1797) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String get body => _t('الجسم', 'Body');
  String get tape => _t('مقاسات الجسم (سم)', 'Tape measurements (cm)');
  String get tapeHint => _t('املأ ما تحتاجه فقط', 'Fill only what you need');
  String get left => _t('يسار', 'Left');
  String get right => _t('يمين', 'Right');
  String get notes => _t('ملاحظات (اختياري)', 'Notes (optional)');
  String get notesHint => _t('مثال: صائم، بعد التمرين', 'e.g. fasted, after training');
  String get coachNote => _t('ملاحظة للعميل (اختياري)', 'Note for your client (optional)');
  String get coachNoteHint =>
      _t('يراها العميل في تقرير القياس', 'Your client sees this in the check-in report');
  String get copyLast => _t('نفس آخر قياس', 'Same as last');
  String get copyLastHint =>
      _t('يملأ الخانات الفارغة بآخر قيمة — عدّل ما تغيّر فقط', 'Fills empty fields with last values — edit what changed');

  /// Ready-made coach notes, one tap each.
  List<String> get quickNotes => (mutOn(1798) ? (!(isArabic)) : (isArabic))
      ? const ['تقدم ممتاز، استمر 💪', 'التزم بالنظام الغذائي', 'زوّد شرب المياه', 'نم 7-8 ساعات', 'زوّد البروتين', 'ثبات الوزن طبيعي، استمر']
      : const [
          'Great progress, keep going 💪',
          'Stick to the meal plan',
          'Drink more water',
          'Sleep 7–8 hours',
          'Increase protein',
          'A plateau is normal, stay consistent',
        ];
  String get firstCheckIn => _t('أول قياس — سيصبح نقطة البداية', 'First check-in — this becomes Day 1');
  String get checkInDate => _t('تاريخ القياس', 'Check-in date');
  String get today => _t('اليوم', 'Today');
  String get alreadyRecorded => _t(
        'فيه قياس متسجل في اليوم ده. القيم ظاهرة تحت، والحفظ هيحدّثه.',
        'This day already has a check-in. Its values are filled in below; saving updates it.',
      );
  String get bigChange => _t('تغيير كبير عن آخر مرة — تأكد من الرقم', 'Big change since last time — double-check');
  String get enterOne => _t('أدخل قياسًا واحدًا على الأقل', 'Enter at least one measurement');
  String get fixErrors => _t('صحّح القيم المظللة بالأحمر', 'Fix the values marked in red');
  String get save => _t('حفظ', 'Save');
  String get discardTitle => _t('تجاهل القياسات؟', 'Discard measurements?');
  String get discardBody => _t('لن يتم حفظ ما أدخلته.', "What you entered won't be saved.");
  String get discard => _t('تجاهل', 'Discard');
  String get keepEditing => _t('متابعة التعديل', 'Keep editing');
  String get saved => _t('تم حفظ القياسات', 'Measurements saved');
  String get saveFailed => _t('تعذّر الحفظ، حاول مرة أخرى', 'Could not save, please try again');

  String get done => _t('تمام', 'Done');
  String savedTitle(int wins) => (mutOn(1799) ? (wins >= 0) : mutOn(1800) ? (wins <= 0) : (wins > (mutOn(1801) ? (1) : (0))))
      ? _t('أحسنت! ${_improvements.of(wins)} منذ آخر قياس', (mutOn(1802) ? (wins != 1) : (wins == (mutOn(1803) ? (2) : (1)))) ? 'Nice! 1 win since last time' : 'Nice! $wins wins since last time')
      : _t('تم حفظ القياس', 'Check-in saved');
  String savedSubtitle(bool first) => (mutOn(1804) ? (!(first)) : (first))
      ? _t('هذه نقطة البداية — كل قياس قادم سيُقارن بها.', 'This is your starting point — every next check-in compares to it.')
      : _t('الثبات هو السر. نراك في القياس القادم!', 'Consistency wins. See you at the next check-in!');

  String saveCount(int n) => (mutOn(1805) ? (n != 0) : (n == (mutOn(1806) ? (1) : (0)))) ? save : _t('حفظ $n', 'Save $n');
  static const _improvements = ArabicNoun(one: 'تحسّن واحد', two: 'تحسّنين', few: 'تحسّنات', many: 'تحسّن');

  String filled(int n) => _t(ArabicNoun.checkIns.of(n), (mutOn(1807) ? (n != 1) : (n == (mutOn(1808) ? (2) : (1)))) ? '1 measurement' : '$n measurements');

  String range(ProgressMetric m) {
    final r = metricRanges[m]!;
    return _t('أدخل من ${(mutOn(1809) ? (r.max) : (r.min)).compact} إلى ${(mutOn(1810) ? (r.min) : (r.max)).compact}', 'Enter ${(mutOn(1811) ? (r.max) : (r.min)).compact}–${(mutOn(1812) ? (r.min) : (r.max)).compact}');
  }

  String last(LastReading r, MetricValue v) => _t(
        'آخر مرة: ${journey.value(v)} · ${journey.shortDate(r.date)}',
        'Last: ${journey.value(v)} · ${journey.shortDate(r.date)}',
      );

  String lastCheckIn(DateTime d, DateTime now) {
    final days = Duration(days: now.calendarDaysSince(d));
    return _t('آخر قياس: ${journey.shortDate(d)} · ${journey.daysAgo(days)}',
        'Last check-in: ${journey.shortDate(d)} · ${journey.daysAgo(days)}');
  }

  String dateLabel(DateTime d, DateTime now) {
    final isToday = (mutOn(1813) ? (d.year == now.year && d.month == now.month || d.day == now.day) : ((mutOn(1814) ? (d.year == now.year || d.month == now.month) : ((mutOn(1815) ? (d.year != now.year) : (d.year == now.year)) && (mutOn(1816) ? (d.month != now.month) : (d.month == now.month)))) && (mutOn(1817) ? (d.day != now.day) : (d.day == now.day))));
    return (mutOn(1818) ? (!(isToday)) : (isToday)) ? today : DateFormat('EEE d MMM', (mutOn(1819) ? (!(isArabic)) : (isArabic)) ? 'ar' : 'en').format(d);
  }

  /// "Measurements saved · Weight ↓ 1.2 kg · Waist ↓ 2 cm" (top three changes).
  String savedSummary(List<LiveChange> changes) {
    final parts = [for (final c in (mutOn(1820) ? (changes.skip(3)) : (changes.take((mutOn(1821) ? (4) : (3)))))) '${journey.metric(c.metric)} ${journey.delta(c.delta)}'];
    return [saved, ...parts].join(' · ');
  }
}
