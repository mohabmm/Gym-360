import 'package:gymapp_core/gymapp_core.dart';

import '../../domain/journey_snapshot.dart';

/// Egyptian-Arabic-first wording for the home journey cards, with the English counterpart.
class JourneyStrings {
  final bool isArabic;

  const JourneyStrings(this.isArabic);

  String _t(String ar, String en) => isArabic ? ar : en;

  /// "حصة واحدة" / "حصتين" / "5 حصص" / "12 حصة".
  String sessions(int n) {
    if (!isArabic) return n == 1 ? '1 session' : '$n sessions';
    if (n == 1) return 'حصة واحدة';
    if (n == 2) return 'حصتين';
    return n >= 3 && n <= 10 ? '$n حصص' : '$n حصة';
  }

  /// "أسبوع" / "أسبوعين" / "5 أسابيع" / "12 أسبوع".
  String weeks(int n) {
    if (!isArabic) return n == 1 ? '1 week' : '$n weeks';
    if (n == 1) return 'أسبوع';
    if (n == 2) return 'أسبوعين';
    return n >= 3 && n <= 10 ? '$n أسابيع' : '$n أسبوع';
  }

  /// "النهارده" / "امبارح" / "من يومين" / "من 5 أيام" / "من 12 يوم".
  String daysAgo(int n) {
    if (!isArabic) return n == 0 ? 'today' : (n == 1 ? 'yesterday' : '$n days ago');
    if (n == 0) return 'النهارده';
    if (n == 1) return 'امبارح';
    if (n == 2) return 'من يومين';
    return n >= 3 && n <= 10 ? 'من $n أيام' : 'من $n يوم';
  }

  String withCoach(String? coach) => coach == null
      ? _t('رحلتك مع مدربك', 'Your journey with your coach')
      : _t('مع كابتن $coach', 'With Coach $coach');

  String get left => _t('باقية', 'left');

  /// "باقي 3 من 12 حصة".
  String leftOf(int left, int total) => _t('باقي $left من ${sessions(total)}', '$left of ${sessions(total)} left');

  String get freeTrial => _t('تجربة مجانية', 'Free trial');

  String lastSessionWas(int days) => _t('آخر حصة: ${daysAgo(days)}', 'Last session: ${daysAgo(days)}');

  String get firstSessionSoon =>
      _t('أول حصة مع الكابتن هتظهر هنا بكل أرقامها.', 'Your first session with your coach shows up here, with every number.');

  String get lowTitle => _t('باقتك قربت تخلص', 'Your package is almost used up');
  String get renewNow => _t('جدّد دلوقتي وكمّل على نفس المستوى', 'Renew now and keep your momentum');
  String renewWith(String? coach) =>
      coach == null ? _t('عايز أجدد', 'I want to renew') : _t('جدّد مع كابتن $coach', 'Renew with Coach $coach');

  String get finishedTitle => _t('باقتك خلصت', 'Your package is finished');
  String get trialFinishedTitle => _t('حصصك التجريبية خلصت', 'Your free sessions are done');

  /// "14 حصة و10.8 طن مع كابتن بسّام. جدّد وكمّل من مكان ما وقفت."
  String finishedBody(JourneySnapshot j) {
    if (!j.hasHistory) return _t('جدّد مع مدربك وابدأ من جديد.', 'Renew with your coach and start again.');
    final lifted = j.tonnes >= 1 ? _t(' و${tonnes(j.tonnes)} طن', ' and ${tonnes(j.tonnes)} tonnes') : '';
    return _t(
      '${sessions(j.totalSessions)}$lifted مع مدربك لحد دلوقتي. كل أرقامك محفوظة، جدّد وكمّل من مكان ما وقفت.',
      '${sessions(j.totalSessions)}$lifted with your coach so far. Every number is saved: renew and pick up where you stopped.',
    );
  }

  String get renewAtDesk => _t('جدّد باقتك من الاستقبال.', 'Renew your package at the desk.');

  String get welcomeTitle => _t('أهلاً بيك', 'Welcome');
  String get welcomeBody => _t(
        'أول ما الاستقبال يحدد مدربك وباقتك، حصصك وأرقامك وتقدمك هيظهروا هنا.',
        'Once the desk sets your coach and package, your sessions, numbers and progress show up here.',
      );

  String get streakLabel => _t('سلسلة الأسابيع', 'week streak');
  String get bestStreakLabel => _t('أفضل سلسلة', 'best streak');
  String sessionsLabel(int n) =>
      _t(n >= 3 && n <= 10 ? 'حصص مع الكابتن' : 'حصة مع الكابتن', n == 1 ? 'coached session' : 'coached sessions');
  String get tonnesLabel => _t('طن اترفعت', 'tonnes lifted');
  String get kgLabel => _t('كجم اترفعت', 'kg lifted');

  /// 10.84 → "10.8"; 12 → "12".
  String tonnes(double t) {
    final rounded = (t * 10).round() / 10;
    return rounded == rounded.truncateToDouble() ? rounded.toStringAsFixed(0) : rounded.toStringAsFixed(1);
  }

  String get thisWeek => _t('الأسبوع ده', 'This week');
  String weekCount(int n) => n == 0 ? _t('لسه مفيش حصص', 'No sessions yet') : sessions(n);

  String get latestSession => _t('آخر حصة', 'Latest session');
  String sessionTitle(int number, String? day) {
    final label = _t('الحصة $number', 'Session $number');
    return day == null || day.trim().isEmpty ? label : '$label · ${ExerciseDays.display(day, isArabic)}';
  }

  String records(int n) {
    if (!isArabic) return n == 1 ? '1 new record' : '$n new records';
    if (n == 1) return 'رقم قياسي جديد';
    if (n == 2) return 'رقمين قياسيين';
    return '$n أرقام قياسية';
  }

  String improved(int n) => _t(n == 1 ? 'تمرين اتحسن' : '$n تمارين اتحسنت', n == 1 ? '1 exercise improved' : '$n improved');

  String topSet(String value, String exercise) => _t('أقوى جولة: $value · $exercise', 'Top set: $value · $exercise');

  String coachSaid(String? coach) => coach == null ? _t('كلمة المدرب', 'From your coach') : _t('كابتن $coach', 'Coach $coach');
  String nextFocus(String focus) => _t('الحصة الجاية: $focus', 'Next session: $focus');
  String get seeRecap => _t('شوف ملخص الحصة', 'See the session recap');

  String nextMilestone(int target) => _t('المحطة الجاية: ${sessions(target)}', 'Next milestone: ${sessions(target)}');
  String milestoneLeft(int left) => _t('فاضل ${sessions(left)}', '${sessions(left)} to go');
}
