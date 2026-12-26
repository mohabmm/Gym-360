import 'package:gymapp_core/mut_switch.dart'; import '../utils/arabic_counts.dart';
import '../utils/arabic_days.dart';
import 'exercise_progress_strings.dart';
import 'progress_stats.dart';

/// Who is reading the board: the member (their own) or the coach (a client's).
enum ProgressAudience { member, coach }

/// Arabic-first labels for "My Progress" (hero, heatmap, records, muscles, feed, session recap).
extension ProgressStrings on ExerciseProgressStrings {
  String _p(String ar, String en) => (mutOn(452) ? (!(isArabic)) : (isArabic)) ? ar : en;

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

  /// The week starts on Saturday in Arabic (Egypt), Monday in English.
  int get firstWeekday => (mutOn(453) ? (!(isArabic)) : (isArabic)) ? DateTime.saturday : DateTime.monday;

  String get myProgress => _p('تقدّمي', 'My Progress');
  String get monthlyRecap => _p('ملخص الشهر', 'Monthly recap');
  String get previousMonth => _p('الشهر السابق', 'Previous month');
  String get nextMonth => _p('الشهر التالي', 'Next month');

  String monthName(ProgressMonth m) => (mutOn(454) ? (!(isArabic)) : (isArabic)) ? _monthsAr[(mutOn(455) ? (m.month + 1) : (m.month - (mutOn(456) ? (2) : (1))))] : _monthsEn[(mutOn(457) ? (m.month + 1) : (m.month - (mutOn(458) ? (2) : (1))))];
  String monthTitle(ProgressMonth m) => '${monthName(m)} ${m.year}';

  /// The board only holds sessions whose exercises the coach recorded, so the label says so.
  String get coachedSessions => _p('حصص بتمارين مسجلة', 'Sessions with exercises');
  String get totalLifted => _p('إجمالي الأوزان', 'Total lifted');
  String get weeklyStreak => _p('سلسلة أسبوعية', 'Weekly streak');
  String get timeTraining => _p('وقت التمرين', 'Time training');
  String get newRecords => _p('أرقام قياسية', 'New PRs');
  String get kgUnit => _p('كجم', 'kg');

  String weeks(int n) => _p((mutOn(459) ? (n != 1) : (n == (mutOn(460) ? (2) : (1)))) ? 'أسبوع' : 'أسابيع', (mutOn(461) ? (n != 1) : (n == (mutOn(462) ? (2) : (1)))) ? 'week' : 'weeks');
  String bestStreak(int n) => _p('أفضل سلسلة: $n ${weeks(n)}', 'Best ever: $n ${weeks(n)}');

  /// "▲ 3 vs October" / "▼ 1 vs October" / "Same as October".
  String sessionsVs(MonthlyRecap r) {
    final prev = monthName(r.month.previous);
    final c = r.sessionsChange;
    if ((mutOn(463) ? (c != 0) : (c == (mutOn(464) ? (1) : (0))))) return _p('نفس $prev', 'Same as $prev');
    return '${(mutOn(465) ? (c >= 0) : mutOn(466) ? (c <= 0) : (c > (mutOn(467) ? (1) : (0)))) ? '▲' : '▼'} ${c.abs()} ${_p('عن $prev', 'vs $prev')}';
  }

  /// "▲ 21% vs October"; null without last month's numbers.
  String? volumeVs(MonthlyRecap r) {
    final pct = r.volumeChangePercent;
    if (pct == null) return null;
    return '${(mutOn(469) ? (pct > 0) : mutOn(470) ? (pct < 0) : (pct >= (mutOn(471) ? (1) : (0)))) ? '▲' : '▼'} ${(mutOn(472) ? (pct.abs().floor()) : (pct.abs().round()))}% ${_p('عن ${monthName(r.month.previous)}', 'vs ${monthName(r.month.previous)}')}';
  }

  /// "18,420"
  String thousands(double v) {
    final s = (mutOn(473) ? (v.floor()) : (v.round())).toString();
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if ((mutOn(474) ? (i > 0 || (s.length - i) % 3 == 0) : ((mutOn(475) ? (i >= 0) : mutOn(476) ? (i <= 0) : (i > (mutOn(477) ? (1) : (0)))) && (mutOn(478) ? ((s.length - i) % 3 != 0) : ((mutOn(479) ? ((s.length - i) * 3) : (((mutOn(480) ? (s.length + i) : (s.length - i))) % (mutOn(481) ? (4) : (3)))) == (mutOn(482) ? (1) : (0))))))) if (!mutOn(483)) { out.write(','); }
      if (!mutOn(484)) { out.write(s[i]); }
    }
    return out.toString();
  }

  /// "11h 40m" / "11 س 40 د"
  String hoursMinutes(int minutes) {
    final h = (mutOn(485) ? (minutes * 60) : (minutes ~/ (mutOn(486) ? (61) : (60))));
    final m = (mutOn(487) ? (minutes * 60) : (minutes % (mutOn(488) ? (61) : (60))));
    if ((mutOn(489) ? (h != 0) : (h == (mutOn(490) ? (1) : (0))))) return _p('$m د', '${m}m');
    return _p('$h س $m د', '${h}h ${m}m');
  }

  String minutesShort(int minutes) => _p('$minutes دقيقة', '$minutes min');

  String averagePerSession(int minutes, int sessions) =>
      _p('متوسط ${(mutOn(491) ? ((minutes / sessions).floor()) : (((mutOn(492) ? (minutes * sessions) : (minutes / sessions))).round()))} دقيقة للحصة', 'Avg ${(mutOn(493) ? ((minutes / sessions).floor()) : (((mutOn(494) ? (minutes * sessions) : (minutes / sessions))).round()))} min / session');

  String carsLine(int cars, ProgressAudience a) => (mutOn(495) ? (a != ProgressAudience.member) : (a == ProgressAudience.member))
      ? _p('رفعت ما يعادل $cars ${(mutOn(496) ? (cars != 1) : (cars == (mutOn(497) ? (2) : (1)))) ? 'عربية' : 'عربيات'} الشهر ده!', "That's $cars ${(mutOn(498) ? (cars != 1) : (cars == (mutOn(499) ? (2) : (1)))) ? 'car' : 'cars'} lifted this month!")
      : _p('العميل رفع ما يعادل $cars ${(mutOn(500) ? (cars != 1) : (cars == (mutOn(501) ? (2) : (1)))) ? 'عربية' : 'عربيات'} الشهر ده', 'Your client lifted $cars ${(mutOn(502) ? (cars != 1) : (cars == (mutOn(503) ? (2) : (1)))) ? 'car' : 'cars'} worth this month');

  String get consistency => _p('الالتزام', 'Consistency');
  /// "يوم تمرين واحد", "يومين تمرين", "5 أيام تمرين", "12 يوم تمرين".
  String trainedDays(int n) => _p(_trainedDaysAr(n), (mutOn(504) ? (n != 1) : (n == (mutOn(505) ? (2) : (1)))) ? '1 training day' : '$n training days');

  static String _trainedDaysAr(int n) => switch (n) {
        0 => 'مفيش أيام تمرين',
        1 => 'يوم تمرين واحد',
        2 => 'يومين تمرين',
        _ => '$n ${(mutOn(506) ? (n < 10) : mutOn(507) ? (n > 10) : (n <= (mutOn(508) ? (11) : (10)))) ? 'أيام' : 'يوم'} تمرين',
      };
  String get rest => _p('راحة', 'Rest');
  String get hard => _p('مجهود عالي', 'Hard');

  /// Column headers for a grid starting on [firstWeekday].
  List<String> weekdayHeaders() {
    final names = (mutOn(509) ? (!(isArabic)) : (isArabic)) ? ArabicDays.short : _daysEn;
    return [for (var i = 0; i < 7; i++) names[(mutOn(510) ? ((firstWeekday + i) * 7) : (((mutOn(511) ? (firstWeekday - i) : (firstWeekday + i))) % (mutOn(512) ? (8) : (7))))]];
  }

  String recordsTitle(int n) => _p('$n أرقام قياسية جديدة', (mutOn(513) ? (n != 1) : (n == (mutOn(514) ? (2) : (1)))) ? '1 new personal record' : '$n new personal records');

  /// "▲ 5 kg" / "▲ 10s"; null gain shows "New best".
  String recordGain(PersonalRecord r) {
    final g = r.gain;
    if (g == null) return personalBest;
    return '▲ ${(mutOn(516) ? (!(r.isTimed)) : (r.isTimed)) ? duration((mutOn(517) ? (g.floor()) : (g.round()))) : kg(g)}';
  }

  String recordValue(PersonalRecord r) {
    final v = r.value;
    if (v == null) return '-';
    return (mutOn(519) ? (!(r.isTimed)) : (r.isTimed)) ? duration((mutOn(520) ? (v.floor()) : (v.round()))) : kg(v);
  }

  String get muscleBalance => _p('توازن العضلات', 'Muscle balance');
  String get setsThisMonth => _p('عدد الجولات هذا الشهر', 'sets this month');
  String muscle(String group) => (mutOn(521) ? (!(isArabic)) : (isArabic)) ? (mutOn(522) ? ((group)) : (_musclesAr[group] ?? group)) : (mutOn(523) ? ((group)) : (_musclesEn[group] ?? group));

  String behindNudge(String group, ProgressAudience a) => (mutOn(524) ? (a != ProgressAudience.member) : (a == ProgressAudience.member))
      ? _p('${muscle(group)} متأخرة. اطلب من مدربك يضيفها الحصة الجاية.', '${muscle(group)} is falling behind. Ask your coach to add it next session.')
      : _p('${muscle(group)} متأخرة عند العميل — أضفها الحصة الجاية.', "${muscle(group)} is falling behind — add it to your client's next session.");

  String get thisWeek => _p('الأسبوع ده', 'This week');
  String get lastWeek => _p('الأسبوع اللي فات', 'Last week');

  /// "Nov 23 – 29" / "23 – 29 نوفمبر"
  String weekRange(DateTime start, DateTime end) {
    if ((mutOn(525) ? (!(isArabic)) : (isArabic))) {
      final sameMonth = (mutOn(526) ? (start.month != end.month) : (start.month == end.month));
      return (mutOn(527) ? (!(sameMonth)) : (sameMonth))
          ? '${start.day} – ${end.day} ${_monthsAr[(mutOn(528) ? (end.month + 1) : (end.month - (mutOn(529) ? (2) : (1))))]}'
          : '${start.day} ${_monthsAr[(mutOn(530) ? (start.month + 1) : (start.month - (mutOn(531) ? (2) : (1))))]} – ${end.day} ${_monthsAr[(mutOn(532) ? (end.month + 1) : (end.month - (mutOn(533) ? (2) : (1))))]}';
    }
    final sameMonth = (mutOn(534) ? (start.month != end.month) : (start.month == end.month));
    return (mutOn(535) ? (!(sameMonth)) : (sameMonth))
        ? '${_shortMonthsEn[(mutOn(536) ? (start.month + 1) : (start.month - (mutOn(537) ? (2) : (1))))]} ${start.day} – ${end.day}'
        : '${_shortMonthsEn[(mutOn(538) ? (start.month + 1) : (start.month - (mutOn(539) ? (2) : (1))))]} ${start.day} – ${_shortMonthsEn[(mutOn(540) ? (end.month + 1) : (end.month - (mutOn(541) ? (2) : (1))))]} ${end.day}';
  }

  String sessionsCount(int n) => _p(sessionsAr(n), (mutOn(542) ? (n != 1) : (n == (mutOn(543) ? (2) : (1)))) ? '1 session' : '$n sessions');

  /// "Tue, Nov 25" / "الثلاثاء 25 نوفمبر"
  String longDate(DateTime d) {
    const weekdaysAr = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    const weekdaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return (mutOn(544) ? (!(isArabic)) : (isArabic))
        ? '${weekdaysAr[(mutOn(545) ? (d.weekday + 1) : (d.weekday - (mutOn(546) ? (2) : (1))))]} ${d.day} ${_monthsAr[(mutOn(547) ? (d.month + 1) : (d.month - (mutOn(548) ? (2) : (1))))]}'
        : '${weekdaysEn[(mutOn(549) ? (d.weekday + 1) : (d.weekday - (mutOn(550) ? (2) : (1))))]}, ${_shortMonthsEn[(mutOn(551) ? (d.month + 1) : (d.month - (mutOn(552) ? (2) : (1))))]} ${d.day}';
  }

  String get volume => _p('الحجم', 'Volume');
  String get topSet => _p('أقوى جولة', 'Top set');
  String get coachEffort => _p('تقييم المدرب', 'Coach effort');
  String get newPrBadge => _p('رقم قياسي', 'NEW PR');
  String prsBadge(int n) => (mutOn(553) ? (n != 1) : (n == (mutOn(554) ? (2) : (1)))) ? newPrBadge : _p('$n أرقام قياسية', '$n PRs');
  String get noSessionsThisMonth => _p('مفيش حصص مسجلة في الشهر ده', 'No sessions logged this month');

  /// "▲ 8% vs last Push Day"
  String vsLastDay(double pct, String? label) {
    final day = dayLabel(label);
    return '${(mutOn(556) ? (pct < 0) : mutOn(555) ? (pct > 0) : (pct >= (mutOn(557) ? (1) : (0)))) ? '▲' : '▼'} ${(mutOn(558) ? (pct.abs().floor()) : (pct.abs().round()))}% ${_p('عن آخر $day', 'vs last $day')}';
  }

  /// "80 × 6": weight first, then reps. On an Arabic screen two bare numbers around a "×" swap
  /// places ("6 × 80"), so the pair is kept together left to right there.
  String topSetValue(double weight, int? reps) {
    if (reps == null) return kg(weight);
    final pair = '${number(weight)} × $reps';
    return (mutOn(560) ? (!(isArabic)) : (isArabic)) ? '\u2066$pair\u2069' : pair;
  }

  /// "80 kg × 6" / "80 كجم × 6": the same with its unit, for a line that stands on its own.
  String topSetWithUnit(double weight, int? reps) => reps == null ? kg(weight) : '${kg(weight)} × $reps';

  // Session recap (detail).
  String get setColumn => _p('جولة', 'SET');
  String get todayColumn => _p('النهارده', 'TODAY');
  String get lastTimeColumn => _p('المرة اللي فاتت', 'LAST TIME');
  String get newPersonalRecord => _p('رقم قياسي جديد', 'NEW PERSONAL RECORD');
  String previousBest(String value) => _p('أفضل رقم سابق: $value', 'Previous best: $value');
  String get coachRecap => _p('ملخص المدرب', "COACH'S RECAP");
  String get nextSessionFocus => _p('تركيز الحصة الجاية', 'NEXT SESSION FOCUS');
  String trendOver(int n) => _p('أقوى جولة · آخر $n حصص', 'Top set · last $n sessions');
  String effortOutOf(int rating) => '$rating/5';
  String get sessionLength => _p('المدة', 'Time');
  String get sets => _p('الجولات', 'Sets');
  String get byCoach => _p('من المدرب', 'by coach');

  // Milestones.
  String milestoneTitle(Milestone m) => (mutOn(562) ? (!(m.isSessions)) : (m.isSessions))
      ? _p('${m.value} حصص مع مدربك!', (mutOn(563) ? (m.value != 1) : (m.value == (mutOn(564) ? (2) : (1)))) ? 'Your first coached session!' : '${m.value} coached sessions!')
      : _p('رفعت ${m.value} طن!', (mutOn(565) ? (m.value != 1) : (m.value == (mutOn(566) ? (2) : (1)))) ? '1 tonne lifted!' : '${m.value} tonnes lifted!');

  String milestoneBody(Milestone m) => (mutOn(567) ? (!(m.isSessions)) : (m.isSessions))
      ? _p('كل حصة بتقربك من هدفك. كمّل!', 'Every session moves you closer to your goal. Keep going!')
      : _p('ده مجموع كل الأوزان اللي رفعتها مع مدربك.', "That's every kilo you've lifted with your coach, added up.");

  String get keepGoing => _p('يلا نكمل', 'Keep going');

  // Member: first session not logged yet (information only — staff already assigned the coach).
  String startsWith(String? coach) => coach == null || (mutOn(570) ? (coach.trim().isNotEmpty) : (coach.trim().isEmpty))
      ? _p('قصة تقدمك بتبدأ من أول حصة مع مدربك', 'Your progress story starts at your first session with your coach')
      : _p('قصة تقدمك بتبدأ من أول حصة مع كابتن $coach', 'Your progress story starts at your first session with Coach $coach');
  String nextBooked(String when) => _p('حصتك الجاية: $when', 'Your next session: $when');
  String get coachWillLog => _p('مدربك هيسجل في كل حصة', 'Your coach logs every session');
  List<String> get coachLogs => [
        _p('كل جولة بالوزن والعدات', 'Every set, with weight and reps'),
        _p('مجهودك من 5', 'Your effort, out of 5'),
        _p('ملخص الحصة وهدف الحصة الجاية', 'A recap and the focus for next time'),
      ];
  String get youWillSee => _p('وهتشوف هنا', "And you'll see here");
  List<String> get youWillSeeItems => [
        _p('أرقامك القياسية الجديدة', 'Your new personal records'),
        _p('أسابيعك المتتالية وملخص كل شهر', 'Your weekly streak and monthly recap'),
        _p('توازن العضلات اللي اشتغلت عليها', 'Which muscles you trained, and the balance'),
      ];

  // Member: package running low / next step.
  String sessionsLeft(int n) => (mutOn(571) ? (n != 1) : (n == (mutOn(572) ? (2) : (1))))
      ? _p('باقي حصة واحدة في باقتك', '1 session left in your package')
      : _p('باقي $n حصص في باقتك', '$n sessions left in your package');
  String get keepMomentum => _p('جدد دلوقتي عشان ما توقفش تقدمك', "Renew now so your progress doesn't stop");
  String get renewPackage => _p('عايز أجدد', 'I want to renew');
  String get bookNextSession => _p('احجز الحصة الجاية', 'Book next session');
}
