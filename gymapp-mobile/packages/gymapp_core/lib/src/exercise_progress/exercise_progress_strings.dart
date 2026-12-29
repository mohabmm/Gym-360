import '../utils/arabic_counts.dart';
import '../progress_journey/progress_journey_model.dart';
import 'exercise_days.dart';
import 'exercise_insights.dart';
import 'exercise_progress_model.dart';
import 'progress_amounts.dart';

/// Arabic-first labels for the exercise board (pt.exercise_progress).
class ExerciseProgressStrings {
  final bool isArabic;

  const ExerciseProgressStrings(this.isArabic);

  String _t(String ar, String en) => isArabic ? ar : en;

  String get title => _t('تمريني', 'My training');
  String get allDays => _t('الكل', 'All');
  String get otherDay => _t('أخرى', 'Other');
  String dayLabel(String? label) => label == null ? otherDay : ExerciseDays.display(label, isArabic);
  String get personalBest => _t('رقم قياسي', 'New best');
  String get targetHit => _t('حققت هدف المدرب', 'Hit coach\'s target');
  String get targetMissed => _t('قريب من هدف المدرب', 'Close to coach\'s target');
  String get nextSession => _t('حصتك القادمة', 'Your next session');
  String targetsSet(int n) =>
      _t('حدد مدربك لك ${ArabicNoun.targets.of(n)}', n == 1 ? 'Your coach set 1 target for you' : 'Your coach set $n targets for you');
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

  String trialProgress(ExerciseProgressSummaryModel s) => s.trialSessionsTotal > 0
      ? _t('الحصص التجريبية: ${s.trialSessionsUsed} من ${s.trialSessionsTotal}',
          'Trial sessions: ${s.trialSessionsUsed} of ${s.trialSessionsTotal}')
      : sessionsLogged(s.sessionsLogged);

  /// Counts the sessions whose exercises the coach recorded (the board holds no others).
  String sessionsLogged(int n) =>
      _t('${sessionsAr(n)} بتمارين مسجلة', n == 1 ? '1 session with exercises logged' : '$n sessions with exercises logged');

  String goalFocus(ProgressGoalType? goal) => switch (goal) {
        ProgressGoalType.buildMuscle => _t('هدفك بناء العضلات: نتابع وزن التمرين', 'Goal: build muscle — we follow your working weight'),
        ProgressGoalType.loseFat => _t('هدفك حرق الدهون: نتابع إجمالي المجهود', 'Goal: lose fat — we follow the total work you do'),
        ProgressGoalType.generalFitness => _t('هدفك لياقة عامة: نتابع قوتك القصوى المقدرة', 'Goal: general fitness — we follow your estimated max'),
        null => _t('نتابع قوتك القصوى المقدرة في كل تمرين', 'We follow your estimated max on every exercise'),
      };

  String headline(BoardInsight insight) {
    if (insight.isBaseline) {
      return _t('تم تسجيل نقطة البداية — الحصة القادمة تُظهر تقدمك', 'Your starting numbers are in — next session shows your progress');
    }
    if (insight.improved == 0) return insight.hasWins ? firstWins : noGainYet;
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
        if (insight.personalBests > 0) _t(ArabicNoun.records.of(insight.personalBests), '${insight.personalBests} new bests'),
        if (insight.targetsHit > 0) targetsHit(insight.targetsHit),
      ].join(' · ');

  String targetsHit(int n) => _t('حققت ${ArabicNoun.targets.of(n)} للمدرب', n == 1 ? '1 coach target hit' : '$n coach targets hit');

  String leadName(ExerciseLead lead) => switch (lead) {
        ExerciseLead.weight => _t('الوزن', 'Weight'),
        ExerciseLead.volume => _t('إجمالي المجهود', 'Total work'),
        ExerciseLead.oneRepMax => _t('القوة القصوى المقدرة', 'Est. max'),
      };

  String get longestHold => _t('أطول ثبات', 'Longest hold');

  /// "60 → 67.5 kg in 6 sessions (+12.5%)" — or "0:40 → 1:00 …" for a timed exercise.
  String change(LeadChange c) {
    final percent = c.percent;
    final sign = (percent ?? 0) > 0 ? '+' : '';
    final pct = percent == null ? '' : ' ($sign${number(percent)}${_t('٪', '%')})';
    String unit(double? v) => c.isTimed ? (v == null ? '-' : duration(v.round())) : kg(v);
    return _t('${unit(c.first)} ← ${unit(c.latest)} في ${sessionsAr(c.sessions)}$pct',
        '${unit(c.first)} → ${unit(c.latest)} in ${c.sessions} sessions$pct');
  }

  /// What the member did, set by set: "12×60 · 10×70 · 8×80 kg", "45s · 40s · 30s", "12 · 10 reps".
  String entryLine(ExerciseEntryModel e) {
    final sets = e.setEntries.isEmpty ? _setsOf(e) : e.setEntries;
    if (sets.isEmpty) return _prescription('${e.sets} × ${e.reps}', e.weight);
    if (e.isTimed) return sets.map(_timedSet).join(' · ');
    final unit = sets.any((s) => s.weight != null) ? _t('كجم', 'kg') : _t(ArabicNoun.reps.beside(sets.last.reps ?? 0), 'reps');
    return '${sets.map((s) => _pair(s)).join(' · ')} $unit';
  }

  /// The sets of an old row, kept as "10,8,8" or as one count for all; none when it says a range.
  List<ExerciseSetEntryModel> _setsOf(ExerciseEntryModel e) {
    final counts = e.reps.split(',').map((r) => int.tryParse(r.trim())).toList();
    if (e.isTimed || counts.contains(null)) return const [];
    final each = counts.length == 1 ? List.filled(e.sets, counts.single) : counts;
    return [for (final reps in each) ExerciseSetEntryModel(reps: reps, weight: e.weight)];
  }

  String _pair(ExerciseSetEntryModel s) => s.weight == null ? '${s.reps ?? 0}' : repsByKilos(s.reps ?? 0, s.weight!);

  /// The coach's per-set remarks: "S2 (10×70 kg): last 2 reps assisted" — one per set that has one.
  List<String> setNotes(ExerciseEntryModel e) => [
        for (final (i, s) in e.setEntries.indexed)
          if (s.hasNote) '${_t('م${i + 1}', 'S${i + 1}')} (${_oneSet(s, e.isTimed)}): ${s.note}',
      ];

  String _oneSet(ExerciseSetEntryModel s, bool timed) {
    if (timed) return _timedSet(s);
    return s.weight == null ? _pair(s) : '${_pair(s)} ${_t('كجم', 'kg')}';
  }

  String _timedSet(ExerciseSetEntryModel s) {
    final time = duration(s.seconds ?? 0);
    return s.weight == null ? time : '$time +${kg(s.weight)}';
  }

  /// "3 × 8-10 · 60 kg", as the plan writes it too.
  String target(ExerciseTargetModel t) => _prescription(
        t.sets != null || (t.reps?.isNotEmpty ?? false) || t.seconds != null
            ? '${t.sets ?? '-'} × ${t.seconds != null ? duration(t.seconds!) : t.reps ?? '-'}'
            : null,
        t.weight,
      );

  String _prescription(String? sets, double? weight) => [sets, if (weight != null) kg(weight)].nonNulls.join(' · ');

  /// 45 → "45s" / "45ث"; 90 → "1:30".
  String duration(int seconds) {
    if (seconds < 60) return '$seconds${_t('ث', 's')}';
    final rest = (seconds % 60).toString().padLeft(2, '0');
    return '${seconds ~/ 60}:$rest';
  }

  String kg(double? value) => value == null ? '-' : '${number(value)} ${_t('كجم', 'kg')}';

  String number(double value) {
    final rounded = (value * 10).round() / 10;
    return rounded == rounded.truncateToDouble() ? rounded.toStringAsFixed(0) : rounded.toStringAsFixed(1);
  }

  String date(DateTime d) => '${d.day}/${d.month}';
}
