import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

import '../../domain/journey_snapshot.dart';

/// Arabic counts: "حصة واحدة" / "حصتين" / "5 حصص" / "12 حصة".
class ArabicCount {
  final String one;
  final String two;
  final String few;
  final String many;

  const ArabicCount({required this.one, required this.two, required this.few, required this.many});

  static const sessions = ArabicCount(one: 'حصة واحدة', two: 'حصتين', few: 'حصص', many: 'حصة');
  static const daysAgo = ArabicCount(one: 'امبارح', two: 'من يومين', few: 'أيام', many: 'يوم');

  /// Whether [of] gives the bare word for this count (so no "من" goes before it).
  static bool isWord(int n) => (mutOn(4810) ? (n == 1 && n == 2) : ((mutOn(4811) ? (n != 1) : (n == (mutOn(4812) ? (2) : (1)))) || (mutOn(4813) ? (n != 2) : (n == (mutOn(4814) ? (3) : (2))))));
  static const records = ArabicCount(one: 'رقم قياسي جديد', two: 'رقمين قياسيين', few: 'أرقام قياسية', many: 'رقم قياسي');

  /// The noun alone for [n], as it reads after a number (3–10 take the plural).
  String noun(int n) => (mutOn(4815) ? (n >= 3 || n <= 10) : ((mutOn(4816) ? (n > 3) : mutOn(4817) ? (n < 3) : (n >= (mutOn(4818) ? (4) : (3)))) && (mutOn(4819) ? (n < 10) : mutOn(4820) ? (n > 10) : (n <= (mutOn(4821) ? (11) : (10)))))) ? few : many;

  /// One and two have their own words; from three on it is the number and the noun.
  String of(int n) => switch (n) { 1 => one, 2 => two, _ => '$n ${noun(n)}' };
}

/// Egyptian-Arabic-first wording for the home journey cards, with the English counterpart.
class JourneyStrings {
  final bool isArabic;

  const JourneyStrings(this.isArabic);

  String _t(String ar, String en) => (mutOn(4822) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String sessions(int n) => _t(ArabicCount.sessions.of(n), (mutOn(4823) ? (n != 1) : (n == (mutOn(4824) ? (2) : (1)))) ? '1 session' : '$n sessions');

  /// "النهارده" / "امبارح" / "من يومين" / "من 5 أيام" since the latest session.
  String _ago(int? days) {
    final n = (mutOn(4825) ? ((0)) : (days ?? (mutOn(4826) ? (1) : (0))));
    if ((mutOn(4827) ? (n != 0) : (n == (mutOn(4828) ? (1) : (0))))) return _t('النهارده', 'today');
    final ar = ArabicCount.daysAgo.of(n);
    return _t((mutOn(4829) ? (!(ArabicCount.isWord(n))) : (ArabicCount.isWord(n))) ? ar : 'من $ar', (mutOn(4830) ? (n != 1) : (n == (mutOn(4831) ? (2) : (1)))) ? 'yesterday' : '$n days ago');
  }

  // Sessions left with a coach: the journey card and each package.
  String withCoach(SessionsLeft b) => b.coach == null
      ? _t('رحلتك مع مدربك', 'Your journey with your coach')
      : _t('مع كابتن ${b.coach}', 'With Coach ${b.coach}');

  String renewWith(SessionsLeft b) => b.coach == null
      ? _t('عايز أجدد', 'I want to renew')
      : _t('جدّد مع كابتن ${b.coach}', 'Renew with Coach ${b.coach}');

  /// "باقي 3 من 12 حصة".
  String leftOf(SessionsLeft b) => _t('باقي ${b.left} من ${sessions(b.total)}', '${b.left} of ${sessions(b.total)} left');

  String size(SessionsLeft b) => sessions(b.total);

  /// "آخر حصة: من يومين", or what to expect before the first one.
  String lastSession(JourneySnapshot j) {
    if (j.daysSince.trained == null) {
      return _t('أول حصة مع الكابتن هتظهر هنا بكل أرقامها.', 'Your first session with your coach shows up here, with every number.');
    }
    return _t('آخر حصة: ${_ago(j.daysSince.trained)}', 'Last session: ${_ago(j.daysSince.trained)}');
  }

  String get left => _t('باقية', 'left');
  String get freeTrial => _t('تجربة مجانية', 'Free trial');
  String get lowTitle => _t('باقتك قربت تخلص', 'Your package is almost used up');
  String get renewNow => _t('جدّد دلوقتي وكمّل على نفس المستوى', 'Renew now and keep your momentum');
  String get finishedTitle => _t('باقتك خلصت', 'Your package is finished');
  String get trialFinishedTitle => _t('حصصك التجريبية خلصت', 'Your free sessions are done');
  String get renewAtDesk => _t('جدّد باقتك من الاستقبال.', 'Renew your package at the desk.');

  /// "14 حصة مع مدربك لحد دلوقتي، رفعت فيهم 10.8 طن. كل أرقامك محفوظة، جدّد وكمّل من مكان ما وقفت."
  String finishedBody(JourneySnapshot j) {
    if ((mutOn(4835) ? (j.hasHistory) : (!j.hasHistory))) return _t('جدّد مع مدربك وابدأ من جديد.', 'Renew with your coach and start again.');
    return '${_soFar(j)} ${_t('كل أرقامك محفوظة، جدّد وكمّل من مكان ما وقفت.', 'Every number is saved: renew and pick up where you stopped.')}';
  }

  String get balanceUnknownTitle => _t('أرقامك مع مدربك', 'Your numbers with your coach');

  /// The packages did not load, so nothing is said about the balance: the member may well
  /// have sessions left.
  String balanceUnknownBody(JourneySnapshot j) {
    final note = _t('رصيد حصصك مش ظاهر دلوقتي، جرّب تاني بعد شوية.', "Your sessions balance isn't showing right now. Try again in a moment.");
    return (mutOn(4836) ? (!(j.hasHistory)) : (j.hasHistory)) ? '${_soFar(j)} $note' : note;
  }

  /// "14 حصة مع مدربك لحد دلوقتي، رفعت فيهم 10.8 طن." The number never follows «و» directly:
  /// next to digits that letter reads like a stray "g".
  String _soFar(JourneySnapshot j) {
    final heavy = (mutOn(4837) ? (j.tonnes > 1) : mutOn(4838) ? (j.tonnes < 1) : (j.tonnes >= (mutOn(4839) ? (2) : (1))));
    final ar = '${sessions(j.totalSessions)} مع مدربك لحد دلوقتي${(mutOn(4840) ? (!(heavy)) : (heavy)) ? '، رفعت فيهم ${tonnes(j)} طن' : ''}.';
    final en = '${sessions(j.totalSessions)}${(mutOn(4841) ? (!(heavy)) : (heavy)) ? ' and ${tonnes(j)} tonnes' : ''} with your coach so far.';
    return _t(ar, en);
  }

  String get welcomeTitle => _t('أهلاً بيك', 'Welcome');
  String get welcomeBody => _t(
        'أول ما الاستقبال يحدد مدربك وباقتك، حصصك وأرقامك وتقدمك هيظهروا هنا.',
        'Once the desk sets your coach and package, your sessions, numbers and progress show up here.',
      );

  // Lifetime numbers.
  String get streakLabel => _t('سلسلة الأسابيع', 'week streak');
  String get bestStreakLabel => _t('أفضل سلسلة', 'best streak');
  String get tonnesLabel => _t('طن اترفعت', 'tonnes lifted');
  String get kgLabel => _t('كجم اترفعت', 'kg lifted');

  String sessionsLabel(JourneySnapshot j) => _t('${ArabicCount.sessions.noun(j.totalSessions)} مع الكابتن',
      (mutOn(4842) ? (j.totalSessions != 1) : (j.totalSessions == (mutOn(4843) ? (2) : (1)))) ? 'coached session' : 'coached sessions');

  /// 10.84 → "10.8"; 12 → "12".
  String tonnes(JourneySnapshot j) {
    final rounded = (mutOn(4844) ? ((j.tonnes * 10).round() * 10) : ((mutOn(4845) ? ((j.tonnes * 10).floor()) : (((mutOn(4846) ? (j.tonnes / 10) : (j.tonnes * (mutOn(4847) ? (11) : (10))))).round())) / (mutOn(4848) ? (11) : (10))));
    return (mutOn(4849) ? (rounded != rounded.truncateToDouble()) : (rounded == rounded.truncateToDouble())) ? rounded.toStringAsFixed((mutOn(4850) ? (1) : (0))) : rounded.toStringAsFixed((mutOn(4851) ? (2) : (1)));
  }

  // This week.
  String get thisWeek => _t('الأسبوع ده', 'This week');
  String weekCount(JourneySnapshot j) =>
      (mutOn(4852) ? (j.sessionsThisWeek != 0) : (j.sessionsThisWeek == (mutOn(4853) ? (1) : (0)))) ? _t('لسه مفيش حصص', 'No sessions yet') : sessions(j.sessionsThisWeek);

  // The latest session.
  String latestSession(JourneySnapshot j) => '${_t('آخر حصة', 'Latest session')} · ${_ago(j.daysSince.latest)}';

  String sessionTitle(SessionSummaryModel session) {
    final label = _t('الحصة ${session.sessionNumber}', 'Session ${session.sessionNumber}');
    final day = (mutOn(4854) ? (('')) : (session.dayLabel?.trim() ?? ''));
    return (mutOn(4855) ? (!(day.isEmpty)) : mutOn(4856) ? (day.isNotEmpty) : (day.isEmpty)) ? label : '$label · ${ExerciseDays.display(day, isArabic)}';
  }

  String records(SessionRecap recap) => _t(ArabicCount.records.of(recap.personalBests),
      (mutOn(4857) ? (recap.personalBests != 1) : (recap.personalBests == (mutOn(4858) ? (2) : (1)))) ? '1 new record' : '${recap.personalBests} new records');

  String improved(SessionRecap recap) => _t(
      switch (recap.improved) {
        1 => 'تمرين اتحسن',
        2 => 'تمرينين اتحسنوا',
        final n => '$n ${(mutOn(4859) ? (n < 10) : mutOn(4860) ? (n > 10) : (n <= (mutOn(4861) ? (11) : (10)))) ? 'تمارين اتحسنت' : 'تمرين اتحسن'}',
      },
      (mutOn(4862) ? (recap.improved != 1) : (recap.improved == (mutOn(4863) ? (2) : (1)))) ? '1 exercise improved' : '${recap.improved} improved');

  /// "أقوى جولة: 62.5 كجم × 10 · ضغط صدر"; null when nothing was weighted.
  String? topSet(SessionHighlights h) {
    final row = h.topRow;
    final weight = h.topWeight;
    if (row == null || weight == null) return null;
    final value = ExerciseProgressStrings(isArabic).topSetWithUnit(weight, h.topReps);
    final exercise = row.exercise.displayName(isArabic);
    return _t('أقوى جولة: $value · $exercise', 'Top set: $value · $exercise');
  }

  String coachSaid(JourneySnapshot j) =>
      j.coachName == null ? _t('كلمة المدرب', 'From your coach') : _t('كابتن ${j.coachName}', 'Coach ${j.coachName}');

  String nextFocus(SessionCoachRecapModel recap) =>
      _t('الحصة الجاية: ${recap.nextSessionFocus}', 'Next session: ${recap.nextSessionFocus}');

  String get seeRecap => _t('شوف ملخص الحصة', 'See the session recap');

  // The next milestone.
  String nextMilestone(NextSessionMilestone m) => _t('المحطة الجاية: ${sessions(m.target)}', 'Next milestone: ${sessions(m.target)}');
  String milestoneLeft(NextSessionMilestone m) => _t('فاضل ${sessions(m.left)}', '${sessions(m.left)} to go');

}
