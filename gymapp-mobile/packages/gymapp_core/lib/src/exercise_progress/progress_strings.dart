import 'package:gymapp_core/mut_switch.dart'; import '../utils/arabic_days.dart';
import 'exercise_progress_strings.dart';
import 'progress_amounts.dart';
import 'progress_stats.dart';

/// Who is reading the board: the member (their own) or the coach (a client's).
enum ProgressAudience { member, coach }

/// Arabic-first labels for "My Progress" (hero, heatmap, records, muscles, feed).
extension ProgressStrings on ExerciseProgressStrings {
  String _p(String ar, String en) => (mutOn(524) ? (!(isArabic)) : (isArabic)) ? ar : en;

  static const _monthsAr = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
  static const _monthsEn = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  static const _shortMonthsEn = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  /// Sun … Sat, by `DateTime.weekday % 7`.
  static const _daysEn = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

  static const _musclesAr = {
    'Chest': 'الصدر',
    'Back': 'الظهر',
    'Shoulders': 'الكتف',
    'Biceps': 'الباي',
    'Triceps': 'التراي',
    'Legs': 'الرجل',
    'Glutes': 'الجلوتس',
    'Core': 'البطن',
    'Cardio': 'الكارديو',
    'FullBody': 'الجسم كامل',
  };
  static const _musclesEn = {'FullBody': 'Full body'};

  /// A gym week in Egypt starts on Saturday, whatever the language: "this week" is one number.
  int get firstWeekday => DateTime.saturday;

  String get myProgress => _p('تقدّمي', 'My Progress');
  String get monthlyRecap => _p('ملخص الشهر', 'Monthly recap');
  String get previousMonth => _p('الشهر السابق', 'Previous month');
  String get nextMonth => _p('الشهر التالي', 'Next month');

  String monthName(ProgressMonth m) => (mutOn(525) ? (!(isArabic)) : (isArabic)) ? _monthsAr[(mutOn(526) ? (m.month + 1) : (m.month - (mutOn(527) ? (2) : (1))))] : _monthsEn[(mutOn(528) ? (m.month + 1) : (m.month - (mutOn(529) ? (2) : (1))))];
  String monthTitle(ProgressMonth m) => '${monthName(m)} ${m.year}';

  /// The board only holds sessions whose exercises the coach recorded, so the label says so.
  String get coachedSessions => _p('حصص بتمارين مسجلة', 'Sessions with exercises');
  String get totalLifted => _p('إجمالي الأوزان', 'Total lifted');
  String get weeklyStreak => _p('سلسلة أسبوعية', 'Weekly streak');
  String get timeTraining => _p('وقت التمرين', 'Time training');
  String get newRecords => _p('أرقام قياسية', 'New PRs');
  String get kgUnit => _p('كجم', 'kg');

  /// "▲ 3 vs October" / "▼ 1 vs October" / "Same as October".
  String sessionsVs(MonthlyRecap r) {
    final prev = monthName(r.month.previous);
    final c = r.sessionsChange;
    if ((mutOn(530) ? (c != 0) : (c == (mutOn(531) ? (1) : (0))))) return _p('نفس $prev', 'Same as $prev');
    return '${(mutOn(532) ? (c >= 0) : mutOn(533) ? (c <= 0) : (c > (mutOn(534) ? (1) : (0)))) ? '▲' : '▼'} ${c.abs()} ${_p('عن $prev', 'vs $prev')}';
  }

  /// "▲ 21% vs October"; null without last month's numbers.
  String? volumeVs(MonthlyRecap r) {
    final pct = r.volumeChangePercent;
    if (pct == null) return null;
    final prev = monthName(r.month.previous);
    return (mutOn(536) ? (pct.round() != 0) : ((mutOn(537) ? (pct.floor()) : (pct.round())) == (mutOn(538) ? (1) : (0)))) ? _p('نفس $prev', 'Same as $prev') : '${percentChange(pct)} ${_p('عن $prev', 'vs $prev')}';
  }

  String get consistency => _p('الالتزام', 'Consistency');
  String get rest => _p('راحة', 'Rest');
  String get hard => _p('مجهود عالي', 'Hard');

  /// Column headers for a grid starting on [firstWeekday].
  List<String> weekdayHeaders() {
    final names = (mutOn(539) ? (!(isArabic)) : (isArabic)) ? ArabicDays.short : _daysEn;
    return [for (var i = 0; i < 7; i++) names[(mutOn(540) ? ((firstWeekday + i) * 7) : (((mutOn(541) ? (firstWeekday - i) : (firstWeekday + i))) % (mutOn(542) ? (8) : (7))))]];
  }

  /// "▲ 5 kg" / "▲ 10s"; null gain shows "New best".
  String recordGain(PersonalRecord r) {
    final g = r.gain;
    if (g == null) return personalBest;
    return '▲ ${(mutOn(544) ? (!(r.isTimed)) : (r.isTimed)) ? duration((mutOn(545) ? (g.floor()) : (g.round()))) : kg(g)}';
  }

  String recordValue(PersonalRecord r) {
    final v = r.value;
    if (v == null) return '-';
    return (mutOn(547) ? (!(r.isTimed)) : (r.isTimed)) ? duration((mutOn(548) ? (v.floor()) : (v.round()))) : kg(v);
  }

  String get muscleBalance => _p('توازن العضلات', 'Muscle balance');
  String get setsThisMonth => _p('عدد الجولات هذا الشهر', 'sets this month');
  String muscle(String group) => (mutOn(549) ? (!(isArabic)) : (isArabic)) ? (mutOn(550) ? ((group)) : (_musclesAr[group] ?? group)) : (mutOn(551) ? ((group)) : (_musclesEn[group] ?? group));

  String behindNudge(String group, ProgressAudience a) => (mutOn(552) ? (a != ProgressAudience.member) : (a == ProgressAudience.member))
      ? _p('${muscle(group)} متأخرة. اطلب من مدربك يضيفها الحصة الجاية.', '${muscle(group)} is falling behind. Ask your coach to add it next session.')
      : _p('${muscle(group)} متأخرة عند العميل — أضفها الحصة الجاية.', "${muscle(group)} is falling behind — add it to your client's next session.");

  String get thisWeek => _p('الأسبوع ده', 'This week');
  String get lastWeek => _p('الأسبوع اللي فات', 'Last week');

  /// "Nov 23 – 29" / "23 – 29 نوفمبر"
  String weekRange(DateTime start, DateTime end) {
    if ((mutOn(553) ? (!(isArabic)) : (isArabic))) {
      final sameMonth = (mutOn(554) ? (start.month != end.month) : (start.month == end.month));
      return (mutOn(555) ? (!(sameMonth)) : (sameMonth))
          ? '${start.day} – ${end.day} ${_monthsAr[(mutOn(556) ? (end.month + 1) : (end.month - (mutOn(557) ? (2) : (1))))]}'
          : '${start.day} ${_monthsAr[(mutOn(558) ? (start.month + 1) : (start.month - (mutOn(559) ? (2) : (1))))]} – ${end.day} ${_monthsAr[(mutOn(560) ? (end.month + 1) : (end.month - (mutOn(561) ? (2) : (1))))]}';
    }
    final sameMonth = (mutOn(562) ? (start.month != end.month) : (start.month == end.month));
    return (mutOn(563) ? (!(sameMonth)) : (sameMonth))
        ? '${_shortMonthsEn[(mutOn(564) ? (start.month + 1) : (start.month - (mutOn(565) ? (2) : (1))))]} ${start.day} – ${end.day}'
        : '${_shortMonthsEn[(mutOn(566) ? (start.month + 1) : (start.month - (mutOn(567) ? (2) : (1))))]} ${start.day} – ${_shortMonthsEn[(mutOn(568) ? (end.month + 1) : (end.month - (mutOn(569) ? (2) : (1))))]} ${end.day}';
  }

  /// "Tue, Nov 25" / "الثلاثاء 25 نوفمبر"
  String longDate(DateTime d) {
    const weekdaysAr = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    const weekdaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return (mutOn(570) ? (!(isArabic)) : (isArabic))
        ? '${weekdaysAr[(mutOn(571) ? (d.weekday + 1) : (d.weekday - (mutOn(572) ? (2) : (1))))]} ${d.day} ${_monthsAr[(mutOn(573) ? (d.month + 1) : (d.month - (mutOn(574) ? (2) : (1))))]}'
        : '${weekdaysEn[(mutOn(575) ? (d.weekday + 1) : (d.weekday - (mutOn(576) ? (2) : (1))))]}, ${_shortMonthsEn[(mutOn(577) ? (d.month + 1) : (d.month - (mutOn(578) ? (2) : (1))))]} ${d.day}';
  }

  String get noSessionsThisMonth => _p('مفيش حصص مسجلة في الشهر ده', 'No sessions logged this month');
}
