import '../utils/arabic_counts.dart';
import '../utils/arabic_days.dart';
import 'exercise_progress_strings.dart';
import 'progress_stats.dart';

/// Who is reading the board: the member (their own) or the coach (a client's).
enum ProgressAudience { member, coach }

/// Arabic-first labels for "My Progress" (hero, heatmap, records, muscles, feed, session recap).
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

  String weeks(int n) => _p(ArabicNoun.weeks.beside(n), n == 1 ? 'week' : 'weeks');
  String bestStreak(int n) => _p('أفضل سلسلة: ${ArabicNoun.weeks.of(n)}', 'Best ever: $n ${weeks(n)}');

  /// "▲ 3 vs October" / "▼ 1 vs October" / "Same as October".
  String sessionsVs(MonthlyRecap r) {
    final prev = monthName(r.month.previous);
    final c = r.sessionsChange;
    if (c == 0) return _p('نفس $prev', 'Same as $prev');
    return '${c > 0 ? '▲' : '▼'} ${c.abs()} ${_p('عن $prev', 'vs $prev')}';
  }

  /// "▲ 21% vs October"; null without last month's numbers.
  String? volumeVs(MonthlyRecap r) {
    final pct = r.volumeChangePercent;
    if (pct == null) return null;
    final prev = monthName(r.month.previous);
    return pct.round() == 0 ? _p('نفس $prev', 'Same as $prev') : '${percentChange(pct)} ${_p('عن $prev', 'vs $prev')}';
  }

  String percentChange(double pct) => '${pct > 0 ? '▲' : '▼'} ${pct.abs().round()}%';

  /// "18,420"
  String thousands(double v) {
    final s = v.round().toString();
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
      out.write(s[i]);
    }
    return out.toString();
  }

  /// "11h 40m" / "11 س 40 د"
  String hoursMinutes(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return _p('$m د', '${m}m');
    return _p('$h س $m د', '${h}h ${m}m');
  }

  String minutesShort(int minutes) => _p('$minutes دقيقة', '$minutes min');

  String averagePerSession(int minutes, int sessions) =>
      _p('متوسط ${(minutes / sessions).round()} دقيقة للحصة', 'Avg ${(minutes / sessions).round()} min / session');

  String carsLine(int cars, ProgressAudience a) => a == ProgressAudience.member
      ? _p('رفعت ما يعادل ${ArabicNoun.cars.of(cars)} الشهر ده!', "That's $cars ${cars == 1 ? 'car' : 'cars'} lifted this month!")
      : _p('العميل رفع ما يعادل ${ArabicNoun.cars.of(cars)} الشهر ده', 'Your client lifted $cars ${cars == 1 ? 'car' : 'cars'} worth this month');

  String get consistency => _p('الالتزام', 'Consistency');
  /// "يوم تمرين واحد", "يومين تمرين", "5 أيام تمرين", "12 يوم تمرين".
  String trainedDays(int n) => _p(_trainedDaysAr(n), n == 1 ? '1 training day' : '$n training days');

  static String _trainedDaysAr(int n) => switch (n) {
        0 => 'مفيش أيام تمرين',
        1 => 'يوم تمرين واحد',
        2 => 'يومين تمرين',
        _ => '$n ${n <= 10 ? 'أيام' : 'يوم'} تمرين',
      };
  String get rest => _p('راحة', 'Rest');
  String get hard => _p('مجهود عالي', 'Hard');

  /// Column headers for a grid starting on [firstWeekday].
  List<String> weekdayHeaders() {
    final names = isArabic ? ArabicDays.short : _daysEn;
    return [for (var i = 0; i < 7; i++) names[(firstWeekday + i) % 7]];
  }

  String recordsTitle(int n) => _p(ArabicNoun.newRecords.of(n), n == 1 ? '1 new personal record' : '$n new personal records');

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
  String get setsThisMonth => _p('عدد الجولات هذا الشهر', 'sets this month');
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

  String sessionsCount(int n) => _p(sessionsAr(n), n == 1 ? '1 session' : '$n sessions');

  /// "Tue, Nov 25" / "الثلاثاء 25 نوفمبر"
  String longDate(DateTime d) {
    const weekdaysAr = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    const weekdaysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return isArabic
        ? '${weekdaysAr[d.weekday - 1]} ${d.day} ${_monthsAr[d.month - 1]}'
        : '${weekdaysEn[d.weekday - 1]}, ${_shortMonthsEn[d.month - 1]} ${d.day}';
  }

  String get volume => _p('الحجم', 'Volume');
  String get topSet => _p('أقوى جولة', 'Top set');
  String get coachEffort => _p('تقييم المدرب', 'Coach effort');
  String get newPrBadge => _p('رقم قياسي', 'NEW PR');
  String prsBadge(int n) => n == 1 ? newPrBadge : _p(ArabicNoun.records.of(n), '$n PRs');
  String get noSessionsThisMonth => _p('مفيش حصص مسجلة في الشهر ده', 'No sessions logged this month');

  /// "▲ 8% vs last Push Day"
  String vsLastDay(double pct, String? label) {
    final day = dayLabel(label);
    return pct.round() == 0 ? _p('زي آخر $day', 'Same as last $day') : '${percentChange(pct)} ${_p('عن آخر $day', 'vs last $day')}';
  }

  /// "80 × 6": weight first, then reps. On an Arabic screen two bare numbers around a "×" swap
  /// places ("6 × 80"), so the pair is kept together left to right there.
  String topSetValue(double weight, int? reps) {
    if (reps == null) return kg(weight);
    final pair = '${number(weight)} × $reps';
    return isArabic ? '\u2066$pair\u2069' : pair;
  }

  /// "80 kg × 6" / "80 كجم × 6": the same with its unit, for a line that stands on its own.
  String topSetWithUnit(double weight, int? reps) => reps == null ? kg(weight) : '${kg(weight)} × $reps';

  // Session recap (detail).
  String get setColumn => _p('جولة', 'SET');
  String get thisTimeColumn => _p('الحصة دي', 'THIS TIME');
  String get lastTimeColumn => _p('المرة اللي فاتت', 'LAST TIME');
  String get newPersonalRecord => _p('رقم قياسي جديد', 'NEW PERSONAL RECORD');
  String previousBest(String value) => _p('أفضل رقم سابق: $value', 'Previous best: $value');
  String get coachRecap => _p('ملخص المدرب', "COACH'S RECAP");
  String get nextSessionFocus => _p('تركيز الحصة الجاية', 'NEXT SESSION FOCUS');
  String trendOver(int n) => _p('أقوى جولة · آخر ${sessionsAr(n)}', 'Top set · last $n sessions');
  String effortOutOf(int rating) => '$rating/5';
  String get sessionLength => _p('المدة', 'Time');
  String get sets => _p('الجولات', 'Sets');
  String get byCoach => _p('من المدرب', 'by coach');

  // Milestones.
  String milestoneTitle(Milestone m) => m.isSessions
      ? _p(m.value == 1 ? 'أول حصة مع مدربك!' : '${sessionsAr(m.value)} مع مدربك!', m.value == 1 ? 'Your first coached session!' : '${m.value} coached sessions!')
      : _p('رفعت ${m.value} طن!', m.value == 1 ? '1 tonne lifted!' : '${m.value} tonnes lifted!');

  String milestoneBody(Milestone m) => m.isSessions
      ? _p('كل حصة بتقربك من هدفك. كمّل!', 'Every session moves you closer to your goal. Keep going!')
      : _p('ده مجموع كل الأوزان اللي رفعتها مع مدربك.', "That's every kilo you've lifted with your coach, added up.");

  String get keepGoing => _p('يلا نكمل', 'Keep going');

  // Member: first session not logged yet (information only — staff already assigned the coach).
  String startsWith(String? coach) => coach == null || coach.trim().isEmpty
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
  String sessionsLeft(int n) =>
      _p('باقي ${sessionsAr(n)} في باقتك', n == 1 ? '1 session left in your package' : '$n sessions left in your package');
  String get keepMomentum => _p('جدد دلوقتي عشان ما توقفش تقدمك', "Renew now so your progress doesn't stop");
  String get renewPackage => _p('عايز أجدد', 'I want to renew');
  String get bookNextSession => _p('احجز الحصة الجاية', 'Book next session');
}
