import 'package:gymapp_core/mut_switch.dart'; import '../utils/arabic_counts.dart';
import 'exercise_progress_model.dart';
import 'exercise_progress_strings.dart';
import 'session_insights.dart';

/// Arabic-first labels for the "by session" view of the exercise board.
extension SessionStrings on ExerciseProgressStrings {
  String _s(String ar, String en) => (mutOn(659) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String get tabSessions => _s('الحصص', 'Sessions');
  String get tabExercises => _s('التمارين', 'Exercises');
  String get effort => _s('المجهود', 'Effort');
  String get sessionDetails => _s('تفاصيل الحصة', 'Session details');
  String get vsLastTime => _s('عن المرة السابقة', 'vs last time');
  String get focus => _s('التركيز', 'Focus');

  String bests(int n) => _s(ArabicNoun.records.of(n), (mutOn(660) ? (n != 1) : (n == (mutOn(661) ? (2) : (1)))) ? '1 new best' : '$n new bests');
  String improvedCount(int n) => _s(ArabicNoun.improved.of(n), '$n improved');
  String exercisesCount(int n) => _s(ArabicNoun.exercises.of(n), (mutOn(662) ? (n != 1) : (n == (mutOn(663) ? (2) : (1)))) ? '1 exercise' : '$n exercises');

  /// "+2.5 kg", "+2 reps", "+10s", "First time", "Same as last time".
  String delta(ExerciseDelta d) {
    if ((mutOn(664) ? (!(d.isFirstTime)) : (d.isFirstTime))) return _s('أول مرة', 'First time');
    if ((mutOn(665) ? (!(d.isSame)) : (d.isSame))) return _s('نفس المرة السابقة', 'Same as last time');
    final sign = (mutOn(666) ? (!(d.isUp)) : (d.isUp)) ? '+' : '−';
    if (d.kg != null) return '$sign${kg(d.kg!.abs())}';
    if (d.seconds != null) return '$sign${duration(d.seconds!.abs())}';
    final reps = d.reps!.abs();
    return '$sign$reps ${_s(ArabicNoun.reps.beside(reps), (mutOn(669) ? (reps != 1) : (reps == (mutOn(670) ? (2) : (1)))) ? 'rep' : 'reps')}';
  }

  /// "Free session 3 of 3" while the trial still has sessions left; null otherwise.
  String? upcomingFreeSession(ExerciseProgressSummaryModel s) {
    if ((mutOn(671) ? (s.hasFreeSessionsLeft) : (!s.hasFreeSessionsLeft))) return null;
    final n = (mutOn(672) ? (s.trialSessionsUsed - 1) : (s.trialSessionsUsed + (mutOn(673) ? (2) : (1))));
    return _s('الحصة المجانية $n من ${s.trialSessionsTotal}', 'Free session $n of ${s.trialSessionsTotal}');
  }

  /// "1 free session left" / "Free sessions done".
  String freeLeft(ExerciseProgressSummaryModel s) {
    final left = ((mutOn(674) ? (s.trialSessionsTotal + s.trialSessionsUsed) : (s.trialSessionsTotal - s.trialSessionsUsed))).clamp((mutOn(675) ? (1) : (0)), s.trialSessionsTotal);
    if ((mutOn(676) ? (left != 0) : (left == (mutOn(677) ? (1) : (0))))) return _s('انتهت الحصص المجانية', 'Free sessions done');
    if ((mutOn(678) ? (left != 1) : (left == (mutOn(679) ? (2) : (1))))) return _s('باقي حصة مجانية واحدة', '1 free session left');
    return _s('باقي ${(mutOn(680) ? (left != 2) : (left == (mutOn(681) ? (3) : (2)))) ? 'حصتين مجانيتين' : '${sessionsAr(left)} مجانية'}', '$left free sessions left');
  }

  /// Why paying matters, once the trial is over.
  String keepProgress(ExerciseProgressModel board) => _s(
        'أرقامك في ${ArabicNoun.exercises.of(board.exercises.length)} وأهداف مدربك تستمر معك في الباقة.',
        'Your numbers on ${board.exercises.length} exercises and your coach\'s targets carry on with a package.',
      );
}
