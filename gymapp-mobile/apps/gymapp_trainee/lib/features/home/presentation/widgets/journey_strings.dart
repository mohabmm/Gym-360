import 'package:gymapp_core/gymapp_core.dart';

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
  static const records = ArabicCount(one: 'رقم قياسي جديد', two: 'رقمين قياسيين', few: 'أرقام قياسية', many: 'رقم قياسي');

  /// The noun alone for [n], as it reads after a number (3–10 take the plural).
  String noun(int n) => n >= 3 && n <= 10 ? few : many;

  String of(int n, {String prefix = ''}) {
    if (n == 1) return one;
    if (n == 2) return two;
    return '$prefix$n ${noun(n)}';
  }
}

/// Egyptian-Arabic-first wording for the home journey cards, with the English counterpart.
class JourneyStrings {
  final bool isArabic;

  const JourneyStrings(this.isArabic);

  String _t(String ar, String en) => isArabic ? ar : en;

  String sessions(int n) => _t(ArabicCount.sessions.of(n), n == 1 ? '1 session' : '$n sessions');

  String _daysAgo(int n) {
    if (n == 0) return _t('النهارده', 'today');
    return _t(ArabicCount.daysAgo.of(n, prefix: 'من '), n == 1 ? 'yesterday' : '$n days ago');
  }

  static String? _name(String? raw) => raw == null || raw.trim().isEmpty ? null : raw.trim();

  String _withCoach(String? coach) => coach == null
      ? _t('رحلتك مع مدربك', 'Your journey with your coach')
      : _t('مع كابتن $coach', 'With Coach $coach');

  String _renewWith(String? coach) =>
      coach == null ? _t('عايز أجدد', 'I want to renew') : _t('جدّد مع كابتن $coach', 'Renew with Coach $coach');

  String _leftOf(int left, int total) => _t('باقي $left من ${sessions(total)}', '$left of ${sessions(total)} left');

  // The journey card.
  String withCoach(JourneySnapshot j) => _withCoach(j.coachName);
  String leftOf(JourneySnapshot j) => _leftOf(j.sessionsLeft, j.sessionsTotal);
  String renewWith(JourneySnapshot j) => _renewWith(j.coachName);

  /// "آخر حصة: من يومين", or what to expect before the first one.
  String lastSession(JourneySnapshot j) {
    final days = j.daysSinceLatest;
    if (days == null) {
      return _t('أول حصة مع الكابتن هتظهر هنا بكل أرقامها.', 'Your first session with your coach shows up here, with every number.');
    }
    return _t('آخر حصة: ${_daysAgo(days)}', 'Last session: ${_daysAgo(days)}');
  }

  String get left => _t('باقية', 'left');
  String get freeTrial => _t('تجربة مجانية', 'Free trial');
  String get lowTitle => _t('باقتك قربت تخلص', 'Your package is almost used up');
  String get renewNow => _t('جدّد دلوقتي وكمّل على نفس المستوى', 'Renew now and keep your momentum');
  String get finishedTitle => _t('باقتك خلصت', 'Your package is finished');
  String get trialFinishedTitle => _t('حصصك التجريبية خلصت', 'Your free sessions are done');
  String get renewAtDesk => _t('جدّد باقتك من الاستقبال.', 'Renew your package at the desk.');

  /// "14 حصة و10.8 طن مع مدربك لحد دلوقتي. كل أرقامك محفوظة، جدّد وكمّل من مكان ما وقفت."
  String finishedBody(JourneySnapshot j) {
    if (!j.hasHistory) return _t('جدّد مع مدربك وابدأ من جديد.', 'Renew with your coach and start again.');
    final lifted = j.tonnes >= 1 ? _t(' و${tonnes(j)} طن', ' and ${tonnes(j)} tonnes') : '';
    return _t(
      '${sessions(j.totalSessions)}$lifted مع مدربك لحد دلوقتي. كل أرقامك محفوظة، جدّد وكمّل من مكان ما وقفت.',
      '${sessions(j.totalSessions)}$lifted with your coach so far. Every number is saved: renew and pick up where you stopped.',
    );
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
      j.totalSessions == 1 ? 'coached session' : 'coached sessions');

  /// 10.84 → "10.8"; 12 → "12".
  String tonnes(JourneySnapshot j) {
    final rounded = (j.tonnes * 10).round() / 10;
    return rounded == rounded.truncateToDouble() ? rounded.toStringAsFixed(0) : rounded.toStringAsFixed(1);
  }

  // This week.
  String get thisWeek => _t('الأسبوع ده', 'This week');
  String weekCount(JourneySnapshot j) =>
      j.sessionsThisWeek == 0 ? _t('لسه مفيش حصص', 'No sessions yet') : sessions(j.sessionsThisWeek);

  // The latest session.
  String latestSession(JourneySnapshot j) =>
      '${_t('آخر حصة', 'Latest session')} · ${_daysAgo(j.daysSinceLatest ?? 0)}';

  String sessionTitle(SessionSummaryModel session) {
    final label = _t('الحصة ${session.sessionNumber}', 'Session ${session.sessionNumber}');
    final day = _name(session.dayLabel);
    return day == null ? label : '$label · ${ExerciseDays.display(day, isArabic)}';
  }

  String records(SessionRecap recap) => _t(ArabicCount.records.of(recap.personalBests),
      recap.personalBests == 1 ? '1 new record' : '${recap.personalBests} new records');

  String improved(SessionRecap recap) => _t(
      recap.improved == 1 ? 'تمرين اتحسن' : '${recap.improved} تمارين اتحسنت',
      recap.improved == 1 ? '1 exercise improved' : '${recap.improved} improved');

  /// "أقوى جولة: 62.5 × 10 · ضغط صدر"; null when nothing was weighted.
  String? topSet(SessionHighlights h) {
    final row = h.topRow;
    final weight = h.topWeight;
    if (row == null || weight == null) return null;
    final value = ExerciseProgressStrings(isArabic).topSetValue(weight, h.topReps);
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

  // One package ("My packages").
  String packageLeft(SessionPackageModel p) => _leftOf(p.remainingSessions, p.totalSessions);
  String packageCoach(SessionPackageModel p) => _withCoach(_name(p.trainerName));
  String packageRenew(SessionPackageModel p) => _renewWith(_name(p.trainerName));
  String packageSize(SessionPackageModel p) => sessions(p.totalSessions);
}
