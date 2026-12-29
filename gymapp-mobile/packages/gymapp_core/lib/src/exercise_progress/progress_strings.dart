import '../utils/arabic_days.dart';
import 'exercise_progress_strings.dart';
import 'progress_amounts.dart';
import 'progress_stats.dart';

/// Who is reading the board: the member (their own) or the coach (a client's).
enum ProgressAudience { member, coach }

/// Arabic-first labels for "My Progress" (hero, heatmap, records, muscles, feed).
extension ProgressStrings on ExerciseProgressStrings {
  String _p(String ar, String en) => isArabic ? ar : en;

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

  String monthName(ProgressMonth m) => isArabic ? _monthsAr[m.month - 1] : _monthsEn[m.month - 1];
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
    if (c == 0) return _p('نفس $prev', 'Same as $prev');
    return '${c > 0 ? '▲' : '▼'} ${c.abs()} ${_p('عن $prev', 'vs $prev')}';
  }

  /// "▲ 21% vs October"; null without last month's numbers. More than double says nothing in
  /// percent ("1201%" after a month with one session), so then it names what last month was.
  String? volumeVs(MonthlyRecap r) {
    final pct = r.volumeChangePercent;
    if (pct == null) return null;
    final prev = monthName(r.month.previous);
    if (pct > 100) return _p('$prev كان ${thousands(r.previousVolume)} كجم', '$prev was ${thousands(r.previousVolume)} kg');
    return pct.round() == 0 ? _p('نفس $prev', 'Same as $prev') : '${percentChange(pct)} ${_p('عن $prev', 'vs $prev')}';
  }

  String get consistency => _p('الالتزام', 'Consistency');
  String get rest => _p('راحة', 'Rest');
  String get hard => _p('مجهود عالي', 'Hard');

  /// Column headers for a grid starting on [firstWeekday].
  List<String> weekdayHeaders() {
    final names = isArabic ? ArabicDays.short : _daysEn;
    return [for (var i = 0; i < 7; i++) names[(firstWeekday + i) % 7]];
  }

  /// "▲ 5 kg" / "▲ 10s"; null gain shows "New best".
  String recordGain(PersonalRecord r) {
    final g = r.gain;
    if (g == null) return personalBest;
    return '▲ ${r.isTimed ? duration(g.round()) : kg(g)}';
  }

  String recordValue(PersonalRecord r) {
    final v = r.value;
    if (v == null) return '-';
    return r.isTimed ? duration(v.round()) : kg(v);
  }

  String get muscleBalance => _p('توازن العضلات', 'Muscle balance');
  String get setsThisMonth => _p('عدد المجموعات هذا الشهر', 'sets this month');
  String muscle(String group) => isArabic ? _musclesAr[group] ?? group : _musclesEn[group] ?? group;

  String behindNudge(String group, ProgressAudience a) => a == ProgressAudience.member
      ? _p('${muscle(group)} متأخرة. اطلب من مدربك يضيفها الحصة الجاية.', '${muscle(group)} is falling behind. Ask your coach to add it next session.')
      : _p('${muscle(group)} متأخرة عند العميل — أضفها الحصة الجاية.', "${muscle(group)} is falling behind — add it to your client's next session.");

  String get thisWeek => _p('الأسبوع ده', 'This week');
  String get lastWeek => _p('الأسبوع اللي فات', 'Last week');

  /// "Nov 23 – 29" / "23 – 29 نوفمبر"
  String weekRange(DateTime start, DateTime end) {
    if (isArabic) {
      final sameMonth = start.month == end.month;
      return sameMonth
          ? '${start.day} – ${end.day} ${_monthsAr[end.month - 1]}'
          : '${start.day} ${_monthsAr[start.month - 1]} – ${end.day} ${_monthsAr[end.month - 1]}';
    }
    final sameMonth = start.month == end.month;
    return sameMonth
        ? '${_shortMonthsEn[start.month - 1]} ${start.day} – ${end.day}'
        : '${_shortMonthsEn[start.month - 1]} ${start.day} – ${_shortMonthsEn[end.month - 1]} ${end.day}';
  }

  /// "Tue, Nov 25" / "الثلاثاء 25 نوفمبر"
  String longDate(DateTime d) {
    const weekdaysAr = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    const weekdaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return isArabic
        ? '${weekdaysAr[d.weekday - 1]} ${d.day} ${_monthsAr[d.month - 1]}'
        : '${weekdaysEn[d.weekday - 1]}, ${_shortMonthsEn[d.month - 1]} ${d.day}';
  }

  String get noSessionsThisMonth => _p('مفيش حصص مسجلة في الشهر ده', 'No sessions logged this month');
}
