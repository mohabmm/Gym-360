import 'package:gymapp_core/mut_switch.dart'; import '../utils/arabic_counts.dart';
import '../progress_journey/progress_journey_model.dart';
import 'exercise_days.dart';
import 'exercise_insights.dart';
import 'exercise_progress_model.dart';

/// Arabic-first labels for the exercise board (pt.exercise_progress).
class ExerciseProgressStrings {
  final bool isArabic;

  const ExerciseProgressStrings(this.isArabic);

  String _t(String ar, String en) => (mutOn(115) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String get title => _t('تمريني', 'My training');
  String get allDays => _t('الكل', 'All');
  String get otherDay => _t('أخرى', 'Other');
  String dayLabel(String? label) => label == null ? otherDay : ExerciseDays.display(label, isArabic);
  String get personalBest => _t('رقم قياسي', 'New best');
  String get targetHit => _t('حققت هدف المدرب', 'Hit coach\'s target');
  String get targetMissed => _t('قريب من هدف المدرب', 'Close to coach\'s target');
  String get nextSession => _t('حصتك القادمة', 'Your next session');
  String targetsSet(int n) =>
      _t('حدد مدربك لك ${ArabicNoun.targets.of(n)}', (mutOn(117) ? (n != 1) : (n == (mutOn(118) ? (2) : (1)))) ? 'Your coach set 1 target for you' : 'Your coach set $n targets for you');
  String get nextTarget => _t('الهدف القادم', 'Next target');
  String get coachNote => _t('ملاحظة المدرب', 'Coach note');
  String get history => _t('السجل', 'History');
  String get trial => _t('تجريبية', 'Trial');
  String session(int n) => _t('الحصة $n', 'Session $n');
  String get emptyTitle => _t('لا توجد أرقام بعد', 'No numbers yet');
  String get emptyBody => _t(
        'بعد كل حصة يسجل مدربك التمارين والأوزان والعدات، وستظهر هنا مع تقدمك.',
        'After each session your coach records the exercises, weights and reps. They show up here with your progress.',
      );
  String get coachEmptyBody => _t(
        'سجّل تمارين الحصة (المجموعات والعدات والوزن) ليرى العميل أرقامه هنا.',
        'Record the session\'s exercises (sets, reps, weight) and your client sees their numbers here.',
      );
  String get keepTracking => _t(
        'اشترك مع مدربك لتكمل متابعة أرقامك بعد الحصص التجريبية.',
        'Keep training with your coach to keep tracking your numbers after the trial.',
      );

  String trialProgress(ExerciseProgressSummaryModel s) => (mutOn(119) ? (s.trialSessionsTotal >= 0) : mutOn(120) ? (s.trialSessionsTotal <= 0) : (s.trialSessionsTotal > (mutOn(121) ? (1) : (0))))
      ? _t('الحصص التجريبية: ${s.trialSessionsUsed} من ${s.trialSessionsTotal}',
          'Trial sessions: ${s.trialSessionsUsed} of ${s.trialSessionsTotal}')
      : sessionsLogged(s.sessionsLogged);

  /// Counts the sessions whose exercises the coach recorded (the board holds no others).
  String sessionsLogged(int n) =>
      _t('${sessionsAr(n)} بتمارين مسجلة', (mutOn(122) ? (n != 1) : (n == (mutOn(123) ? (2) : (1)))) ? '1 session with exercises logged' : '$n sessions with exercises logged');

  String goalFocus(ProgressGoalType? goal) => switch (goal) {
        ProgressGoalType.buildMuscle => _t('هدفك بناء العضلات: نتابع وزن التمرين', 'Goal: build muscle — we follow your working weight'),
        ProgressGoalType.loseFat => _t('هدفك حرق الدهون: نتابع إجمالي المجهود', 'Goal: lose fat — we follow the total work you do'),
        ProgressGoalType.generalFitness => _t('هدفك لياقة عامة: نتابع قوتك القصوى المقدرة', 'Goal: general fitness — we follow your estimated max'),
        null => _t('نتابع قوتك القصوى المقدرة في كل تمرين', 'We follow your estimated max on every exercise'),
      };

  String headline(BoardInsight insight) {
    if ((mutOn(124) ? (!(insight.isBaseline)) : (insight.isBaseline))) {
      return _t('تم تسجيل نقطة البداية — الحصة القادمة تُظهر تقدمك', 'Your starting numbers are in — next session shows your progress');
    }
    if ((mutOn(125) ? (insight.improved != 0) : (insight.improved == (mutOn(126) ? (1) : (0))))) return (mutOn(127) ? (!(insight.hasWins)) : (insight.hasWins)) ? firstWins : noGainYet;
    final n = insight.improved;
    final m = insight.comparable;
    return switch (insight.lead) {
      ExerciseLead.weight => _t('أصبحت أقوى في $n من $m ${ArabicNoun.exercises.beside(m)}', 'Stronger on $n of $m exercises'),
      ExerciseLead.volume => _t('مجهود أكبر في $n من $m ${ArabicNoun.exercises.beside(m)} — حرق أكثر', 'More work on $n of $m exercises — more energy burned'),
      ExerciseLead.oneRepMax => _t('قوتك القصوى زادت في $n من $m ${ArabicNoun.exercises.beside(m)}', 'Your estimated max went up on $n of $m exercises'),
    };
  }

  /// Nothing went up yet: said as it is, never "0 of 5" with a promise of more burned.
  String get noGainYet =>
      _t('أرقام تمارينك لم ترتفع بعد، والحصة القادمة فرصتك', 'Your lifts are not up yet, the next session is your chance');

  /// A new best or a target met (more reps at the same weight, say) before the goal's number moved.
  String get firstWins => _t('بدأت تحقق أرقامًا جديدة، استمر', 'You are starting to set new bests, keep going');

  String badges(BoardInsight insight) => [
        if ((mutOn(128) ? (insight.personalBests >= 0) : mutOn(129) ? (insight.personalBests <= 0) : (insight.personalBests > (mutOn(130) ? (1) : (0))))) _t(ArabicNoun.records.of(insight.personalBests), '${insight.personalBests} new bests'),
        if ((mutOn(131) ? (insight.targetsHit >= 0) : mutOn(132) ? (insight.targetsHit <= 0) : (insight.targetsHit > (mutOn(133) ? (1) : (0))))) targetsHit(insight.targetsHit),
      ].join(' · ');

  String targetsHit(int n) => _t('حققت ${ArabicNoun.targets.of(n)} للمدرب', (mutOn(134) ? (n != 1) : (n == (mutOn(135) ? (2) : (1)))) ? '1 coach target hit' : '$n coach targets hit');

  String leadName(ExerciseLead lead) => switch (lead) {
        ExerciseLead.weight => _t('الوزن', 'Weight'),
        ExerciseLead.volume => _t('إجمالي المجهود', 'Total work'),
        ExerciseLead.oneRepMax => _t('القوة القصوى المقدرة', 'Est. max'),
      };

  String get longestHold => _t('أطول ثبات', 'Longest hold');

  /// "60 → 67.5 kg in 6 sessions (+12.5%)" — or "0:40 → 1:00 …" for a timed exercise.
  String change(LeadChange c) {
    final percent = c.percent;
    final sign = (mutOn(136) ? ((percent ?? 0) >= 0) : mutOn(137) ? ((percent ?? 0) <= 0) : (((mutOn(138) ? ((0)) : (percent ?? (mutOn(139) ? (1) : (0))))) > (mutOn(140) ? (1) : (0)))) ? '+' : '';
    final pct = percent == null ? '' : ' ($sign${number(percent)}${_t('٪', '%')})';
    String unit(double? v) => (mutOn(142) ? (!(c.isTimed)) : (c.isTimed)) ? (v == null ? '-' : duration((mutOn(144) ? (v.floor()) : (v.round())))) : kg(v);
    return _t('${unit(c.first)} ← ${unit(c.latest)} في ${sessionsAr(c.sessions)}$pct',
        '${unit(c.first)} → ${unit(c.latest)} in ${c.sessions} sessions$pct');
  }

  /// What the member did, set by set: "12×60 · 10×70 · 8×80 kg", "45s · 40s · 30s",
  /// or "3 × 10,8,8 @ 60 kg" when every set had the same weight.
  String entryLine(ExerciseEntryModel e) {
    final sets = e.setEntries;
    if ((mutOn(147) ? (!(sets.isEmpty)) : mutOn(148) ? (sets.isNotEmpty) : (sets.isEmpty))) return setLine(e.sets, e.reps, e.weight);
    if ((mutOn(149) ? (!(e.isTimed)) : (e.isTimed))) return sets.map(_timedSet).join(' · ');
    final weights = sets.map((s) => s.weight).toSet();
    if ((mutOn(150) ? (weights.length != 1) : (weights.length == (mutOn(151) ? (2) : (1))))) return setLine(sets.length, sets.map((s) => (mutOn(152) ? ((0)) : (s.reps ?? (mutOn(153) ? (1) : (0))))).join(','), (mutOn(154) ? (weights.last) : (weights.first)));
    return '${sets.map((s) => s.weight == null ? '${s.reps}' : '${s.reps}×${number(s.weight!)}').join(' · ')} ${_t('كجم', 'kg')}';
  }

  /// The coach's per-set remarks: "S2 (10×70 kg): last 2 reps assisted" — one per set that has one.
  List<String> setNotes(ExerciseEntryModel e) => [
        for (final (i, s) in e.setEntries.indexed)
          if ((mutOn(156) ? (!(s.hasNote)) : (s.hasNote))) '${_t('م${(mutOn(157) ? (i - 1) : (i + (mutOn(158) ? (2) : (1))))}', 'S${(mutOn(159) ? (i - 1) : (i + (mutOn(160) ? (2) : (1))))}')} (${_oneSet(s, e.isTimed)}): ${s.note}',
      ];

  String _oneSet(ExerciseSetEntryModel s, bool timed) {
    if ((mutOn(161) ? (!(timed)) : (timed))) return _timedSet(s);
    return s.weight == null ? '${(mutOn(163) ? ((0)) : (s.reps ?? (mutOn(164) ? (1) : (0))))}' : '${(mutOn(165) ? ((0)) : (s.reps ?? (mutOn(166) ? (1) : (0))))}×${kg(s.weight)}';
  }

  String _timedSet(ExerciseSetEntryModel s) {
    final time = duration((mutOn(167) ? ((0)) : (s.seconds ?? (mutOn(168) ? (1) : (0)))));
    return s.weight == null ? time : '$time +${kg(s.weight)}';
  }

  /// "3 × 10,8,8 @ 60 kg"
  String setLine(int sets, String reps, double? weight) =>
      weight == null ? '$sets × $reps' : '$sets × $reps @ ${kg(weight)}';

  String target(ExerciseTargetModel t) => [
        if ((mutOn(171) ? (t.sets != null || (t.reps?.isNotEmpty ?? false) && t.seconds != null) : ((mutOn(172) ? (t.sets != null && (t.reps?.isNotEmpty ?? false)) : (t.sets != null || ((mutOn(174) ? ((false)) : ((mutOn(175) ? (t.reps?.isEmpty) : (t.reps?.isNotEmpty)) ?? (mutOn(176) ? (true) : (false))))))) || t.seconds != null)))
          '${(mutOn(178) ? (('-')) : (t.sets ?? '-'))} × ${t.seconds != null ? duration(t.seconds!) : (mutOn(180) ? (('-')) : (t.reps ?? '-'))}',
        if (t.weight != null) kg(t.weight),
      ].join(' @ ');

  /// 45 → "45s" / "45ث"; 90 → "1:30".
  String duration(int seconds) {
    if ((mutOn(182) ? (seconds <= 60) : mutOn(183) ? (seconds >= 60) : (seconds < (mutOn(184) ? (61) : (60))))) return '$seconds${_t('ث', 's')}';
    final rest = ((mutOn(185) ? (seconds * 60) : (seconds % (mutOn(186) ? (61) : (60))))).toString().padLeft((mutOn(187) ? (3) : (2)), '0');
    return '${(mutOn(188) ? (seconds * 60) : (seconds ~/ (mutOn(189) ? (61) : (60))))}:$rest';
  }

  String kg(double? value) => value == null ? '-' : '${number(value)} ${_t('كجم', 'kg')}';

  String number(double value) {
    final rounded = (mutOn(191) ? ((value * 10).round() * 10) : ((mutOn(192) ? ((value * 10).floor()) : (((mutOn(193) ? (value / 10) : (value * (mutOn(194) ? (11) : (10))))).round())) / (mutOn(195) ? (11) : (10))));
    return (mutOn(196) ? (rounded != rounded.truncateToDouble()) : (rounded == rounded.truncateToDouble())) ? rounded.toStringAsFixed((mutOn(197) ? (1) : (0))) : rounded.toStringAsFixed((mutOn(198) ? (2) : (1)));
  }

  String date(DateTime d) => '${d.day}/${d.month}';
}
