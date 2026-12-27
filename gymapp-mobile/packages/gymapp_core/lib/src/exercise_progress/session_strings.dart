import 'package:gymapp_core/mut_switch.dart'; import '../utils/arabic_counts.dart';
import 'exercise_progress_model.dart';
import 'exercise_progress_strings.dart';
import 'session_insights.dart';
import 'session_summary_model.dart';

/// Arabic-first labels for the "by session" view of the exercise board.
extension SessionStrings on ExerciseProgressStrings {
  String _s(String ar, String en) => (mutOn(660) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String get tabSessions => _s('الحصص', 'Sessions');
  String get tabExercises => _s('التمارين', 'Exercises');
  String get coachSays => _s('مدربك يقول', 'Your coach says');
  String get effort => _s('المجهود', 'Effort');
  String get sessionDetails => _s('تفاصيل الحصة', 'Session details');
  String get vsLastTime => _s('عن المرة السابقة', 'vs last time');
  String get focus => _s('التركيز', 'Focus');

  /// "Session 5 · 18/11 · Push Day · Trial"
  String sessionHeading(SessionSummaryModel s) => [
        session(s.sessionNumber),
        date(s.date),
        if (s.dayLabel != null) dayLabel(s.dayLabel),
        if ((mutOn(662) ? (!(s.isTrialSession)) : (s.isTrialSession))) trial,
      ].join(' · ');

  String bests(int n) => _s(ArabicNoun.records.of(n), (mutOn(663) ? (n != 1) : (n == (mutOn(664) ? (2) : (1)))) ? '1 new best' : '$n new bests');
  String improvedCount(int n) => _s(ArabicNoun.improved.of(n), '$n improved');
  String targetsHitCount(int n) => _s('حققت ${ArabicNoun.targets.of(n)}', (mutOn(665) ? (n != 1) : (n == (mutOn(666) ? (2) : (1)))) ? '1 target hit' : '$n targets hit');
  String exercisesCount(int n) => _s(ArabicNoun.exercises.of(n), (mutOn(667) ? (n != 1) : (n == (mutOn(668) ? (2) : (1)))) ? '1 exercise' : '$n exercises');

  /// Folded session: "4 exercises · 1 new best".
  String collapsedLine(SessionRecap recap) => [
        exercisesCount(recap.rows.length),
        if ((mutOn(669) ? (recap.personalBests >= 0) : mutOn(670) ? (recap.personalBests <= 0) : (recap.personalBests > (mutOn(671) ? (1) : (0))))) bests(recap.personalBests),
        if ((mutOn(672) ? (recap.personalBests == 0 || recap.improved > 0) : ((mutOn(673) ? (recap.personalBests != 0) : (recap.personalBests == (mutOn(674) ? (1) : (0)))) && (mutOn(675) ? (recap.improved >= 0) : mutOn(676) ? (recap.improved <= 0) : (recap.improved > (mutOn(677) ? (1) : (0))))))) improvedCount(recap.improved),
      ].join(' · ');

  /// "+2.5 kg", "+2 reps", "+10s", "First time", "Same as last time".
  String delta(ExerciseDelta d) {
    if ((mutOn(678) ? (!(d.isFirstTime)) : (d.isFirstTime))) return _s('أول مرة', 'First time');
    if ((mutOn(679) ? (!(d.isSame)) : (d.isSame))) return _s('نفس المرة السابقة', 'Same as last time');
    final sign = (mutOn(680) ? (!(d.isUp)) : (d.isUp)) ? '+' : '−';
    if (d.kg != null) return '$sign${kg(d.kg!.abs())}';
    if (d.seconds != null) return '$sign${duration(d.seconds!.abs())}';
    final reps = d.reps!.abs();
    return '$sign$reps ${_s(ArabicNoun.reps.beside(reps), (mutOn(683) ? (reps != 1) : (reps == (mutOn(684) ? (2) : (1)))) ? 'rep' : 'reps')}';
  }

  /// "Free session 3 of 3" while the trial still has sessions left; null otherwise.
  String? upcomingFreeSession(ExerciseProgressSummaryModel s) {
    if ((mutOn(685) ? (s.hasFreeSessionsLeft) : (!s.hasFreeSessionsLeft))) return null;
    final n = (mutOn(686) ? (s.trialSessionsUsed - 1) : (s.trialSessionsUsed + (mutOn(687) ? (2) : (1))));
    return _s('الحصة المجانية $n من ${s.trialSessionsTotal}', 'Free session $n of ${s.trialSessionsTotal}');
  }

  /// "1 free session left" / "Free sessions done".
  String freeLeft(ExerciseProgressSummaryModel s) {
    final left = ((mutOn(688) ? (s.trialSessionsTotal + s.trialSessionsUsed) : (s.trialSessionsTotal - s.trialSessionsUsed))).clamp((mutOn(689) ? (1) : (0)), s.trialSessionsTotal);
    if ((mutOn(690) ? (left != 0) : (left == (mutOn(691) ? (1) : (0))))) return _s('انتهت الحصص المجانية', 'Free sessions done');
    if ((mutOn(692) ? (left != 1) : (left == (mutOn(693) ? (2) : (1))))) return _s('باقي حصة مجانية واحدة', '1 free session left');
    return _s('باقي ${(mutOn(694) ? (left != 2) : (left == (mutOn(695) ? (3) : (2)))) ? 'حصتين مجانيتين' : '${sessionsAr(left)} مجانية'}', '$left free sessions left');
  }

  /// Why paying matters, once the trial is over.
  String keepProgress(ExerciseProgressModel board) => _s(
        'أرقامك في ${ArabicNoun.exercises.of(board.exercises.length)} وأهداف مدربك تستمر معك في الباقة.',
        'Your numbers on ${board.exercises.length} exercises and your coach\'s targets carry on with a package.',
      );
}
