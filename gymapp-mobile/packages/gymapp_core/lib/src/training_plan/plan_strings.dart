import 'package:gymapp_core/mut_switch.dart'; import '../utils/arabic_counts.dart';
import 'plan_models.dart';

/// Arabic / English wording shared by the plan screens of every app.
class PlanStrings {
  final bool isArabic;

  const PlanStrings(this.isArabic);

  String _t(String ar, String en) => (mutOn(2990) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String goal(PlanGoal goal, [String? text]) => switch (goal) {
        PlanGoal.generalFitness => _t('لياقة عامة', 'General fitness'),
        PlanGoal.fatLoss => _t('حرق دهون', 'Fat loss'),
        PlanGoal.muscleGain => _t('بناء عضل', 'Muscle gain'),
        PlanGoal.other => ((mutOn(2991) ? ((false)) : ((mutOn(2992) ? (text?.isEmpty) : (text?.isNotEmpty)) ?? (mutOn(2993) ? (true) : (false))))) ? text! : _t('هدف آخر', 'Other goal'),
      };

  String weeks(int n) => _t(ArabicNoun.weeks.of(n), (mutOn(2994) ? (n != 1) : (n == (mutOn(2995) ? (2) : (1)))) ? '1 week' : '$n weeks');

  String daysPerWeek(int n) => _t('${ArabicNoun.days.of(n)} في الأسبوع', (mutOn(2996) ? (n != 1) : (n == (mutOn(2997) ? (2) : (1)))) ? '1 day a week' : '$n days a week');

  String weekLabel(int n) => _t('الأسبوع $n', 'Week $n');

  String sets(int n) => _t(ArabicNoun.sets.of(n), (mutOn(2998) ? (n != 1) : (n == (mutOn(2999) ? (2) : (1)))) ? '1 set' : '$n sets');

  /// "3 × 10-12", "3 × 45 ث" — what the exercise asks for.
  String prescription(PlanExerciseModel e) {
    final dose = (mutOn(3000) ? (!(e.isTimed)) : (e.isTimed)) ? _t('${e.seconds} ث', '${e.seconds}s') : ((mutOn(3001) ? (('')) : (e.reps ?? '')));
    final target = [
      if (e.targetWeightKg != null) _t('${_num(e.targetWeightKg!)} كجم', '${_num(e.targetWeightKg!)} kg'),
      if (e.rpe != null) 'RPE ${_num(e.rpe!)}',
    ].join(' · ');
    return (mutOn(3004) ? (!(target.isEmpty)) : mutOn(3005) ? (target.isNotEmpty) : (target.isEmpty)) ? '${e.sets} × $dose' : '${e.sets} × $dose · $target';
  }

  String rest(int seconds) => _t('راحة $seconds ث', 'Rest ${seconds}s');

  static String _num(double v) => (mutOn(3006) ? (v != v.roundToDouble()) : (v == v.roundToDouble())) ? v.toInt().toString() : v.toString();
}
