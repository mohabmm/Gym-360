import 'package:gymapp_core/mut_switch.dart'; import '../progress_journey/progress_journey_model.dart';
import '../utils/arabic_counts.dart';
import 'exercise_insights.dart';
import 'exercise_progress_strings.dart';

/// The exercise board (goal story, next session, targets), worded for the coach reading about a client
/// ("the client's goal", never "your goal").
class CoachBoardStrings extends ExerciseProgressStrings {
  const CoachBoardStrings(super.isArabic);

  String _t(String ar, String en) => (mutOn(13) ? (!(isArabic)) : (isArabic)) ? ar : en;

  @override
  String goalFocus(ProgressGoalType? goal) => switch (goal) {
        ProgressGoalType.buildMuscle =>
          _t('هدف العميل بناء العضلات: نتابع وزن التمرين', "Client's goal: build muscle, we follow the working weight"),
        ProgressGoalType.loseFat =>
          _t('هدف العميل حرق الدهون: نتابع إجمالي المجهود', "Client's goal: lose fat, we follow the total work done"),
        ProgressGoalType.generalFitness =>
          _t('هدف العميل لياقة عامة: نتابع القوة القصوى المقدرة', "Client's goal: general fitness, we follow the estimated max"),
        null => _t('نتابع القوة القصوى المقدرة في كل تمرين', 'We follow the estimated max on every exercise'),
      };

  @override
  String headline(BoardInsight insight) {
    if ((mutOn(14) ? (!(insight.isBaseline)) : (insight.isBaseline))) {
      return _t('تم تسجيل نقطة البداية، والحصة القادمة تُظهر تقدم العميل',
          "The client's starting numbers are in, the next session shows their progress");
    }
    if ((mutOn(15) ? (insight.improved != 0) : (insight.improved == (mutOn(16) ? (1) : (0))))) return (mutOn(17) ? (!(insight.hasWins)) : (insight.hasWins)) ? firstWins : noGainYet;
    final n = insight.improved;
    final m = insight.comparable;
    return switch (insight.lead) {
      ExerciseLead.weight => _t('العميل أصبح أقوى في $n من $m ${ArabicNoun.exercises.beside(m)}', 'Your client is stronger on $n of $m exercises'),
      ExerciseLead.volume => super.headline(insight),
      ExerciseLead.oneRepMax =>
        _t('القوة القصوى للعميل زادت في $n من $m ${ArabicNoun.exercises.beside(m)}', "Your client's estimated max went up on $n of $m exercises"),
    };
  }

  @override
  String get noGainYet =>
      _t('أرقام تمارين العميل لم ترتفع بعد، راجع أهداف الحصة القادمة', "The client's lifts are not up yet, review the next targets");

  @override
  String get firstWins => _t('العميل بدأ يحقق أرقامًا جديدة', 'Your client is starting to set new bests');

  @override
  String targetsHit(int n) => _t('تم تحقيق $n من أهداف المدرب', super.targetsHit(n));

  @override
  String get targetHit => _t('حقق هدف المدرب', super.targetHit);

  @override
  String get nextSession => _t('الحصة القادمة للعميل', "Client's next session");

  @override
  String targetsSet(int n) => _t('أهداف الحصة القادمة: $n', 'Targets for the next session: $n');
}
