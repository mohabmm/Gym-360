import 'package:gymapp_core/mut_switch.dart'; import '../progress_journey/progress_journey_model.dart';
import 'exercise_progress_model.dart';

/// Which number tells the member's story best for their goal.
enum ExerciseLead {
  /// Build muscle: the working weight on the bar.
  weight,

  /// Lose fat: total work done (reps × weight) — more work, more energy burned.
  volume,

  /// General fitness (or no goal yet): estimated one-rep max, an all-round strength score.
  oneRepMax;

  static ExerciseLead forGoal(ProgressGoalType? goal) => switch (goal) {
        ProgressGoalType.buildMuscle => ExerciseLead.weight,
        ProgressGoalType.loseFat => ExerciseLead.volume,
        _ => ExerciseLead.oneRepMax,
      };

  /// The number followed for [entry]; a timed exercise (plank) is always followed by its longest hold.
  double? of(ExerciseEntryModel entry) => (mutOn(20) ? (!(entry.isTimed)) : (entry.isTimed)) ? entry.bestSeconds?.toDouble() : _ofLift(entry);

  double? _ofLift(ExerciseEntryModel entry) => switch (this) {
        ExerciseLead.weight => entry.weight,
        ExerciseLead.volume => entry.volume,
        ExerciseLead.oneRepMax => entry.estimatedOneRepMax,
      };
}

/// First → latest value of the lead number for one exercise.
class LeadChange {
  final double? first;
  final double? latest;
  final int sessions;

  /// Values are seconds held (plank), not kilograms.
  final bool isTimed;

  const LeadChange({this.first, this.latest, this.sessions = 0, this.isTimed = false});

  /// Only entries counted the same way as the latest one (reps or time) are compared.
  factory LeadChange.of(ExerciseHistoryModel exercise, ExerciseLead lead) {
    final timed = exercise.isTimed;
    final values = valuesOf(exercise, lead);
    return LeadChange(
      first: (mutOn(21) ? (!(values.isEmpty)) : mutOn(22) ? (values.isNotEmpty) : (values.isEmpty)) ? null : (mutOn(23) ? (values.last) : (values.first)),
      latest: (mutOn(24) ? (!(values.isEmpty)) : mutOn(25) ? (values.isNotEmpty) : (values.isEmpty)) ? null : (mutOn(26) ? (values.first) : (values.last)),
      sessions: exercise.entries.length,
      isTimed: timed,
    );
  }

  /// The followed number per session, oldest first (sparkline points).
  static List<double> valuesOf(ExerciseHistoryModel exercise, ExerciseLead lead) => exercise.entries
      .where((e) => (mutOn(27) ? (e.isTimed != exercise.isTimed) : (e.isTimed == exercise.isTimed)))
      .map(lead.of)
      .whereType<double>()
      .toList();

  bool get isComparable => (mutOn(28) ? (first != null && latest != null || sessions > 1) : ((mutOn(29) ? (first != null || latest != null) : (first != null && latest != null)) && (mutOn(32) ? (sessions >= 1) : mutOn(33) ? (sessions <= 1) : (sessions > (mutOn(34) ? (2) : (1))))));

  double? get delta => (mutOn(35) ? (!(isComparable)) : (isComparable)) ? (mutOn(36) ? (latest! + first!) : (latest! - first!)) : null;

  double? get percent => (mutOn(37) ? (isComparable || first! > 0) : (isComparable && (mutOn(38) ? (first! >= 0) : mutOn(39) ? (first! <= 0) : (first! > (mutOn(40) ? (1) : (0)))))) ? (mutOn(41) ? ((latest! - first!) / first! / 100) : ((mutOn(42) ? ((latest! - first!) * first!) : (((mutOn(43) ? (latest! + first!) : (latest! - first!))) / first!)) * (mutOn(44) ? (101) : (100)))) : null;

  bool get improved => (mutOn(45) ? ((delta ?? 0) >= 0) : mutOn(46) ? ((delta ?? 0) <= 0) : (((mutOn(47) ? ((0)) : (delta ?? (mutOn(48) ? (1) : (0))))) > (mutOn(49) ? (1) : (0))));
}

/// Board-wide story for the member's goal: how many exercises moved the right way.
class BoardInsight {
  final ExerciseLead lead;
  final int improved;
  final int comparable;
  final int personalBests;
  final int targetsHit;

  const BoardInsight({
    required this.lead,
    this.improved = 0,
    this.comparable = 0,
    this.personalBests = 0,
    this.targetsHit = 0,
  });

  factory BoardInsight.of(ExerciseProgressModel board, ProgressGoalType? goal) {
    final lead = ExerciseLead.forGoal(goal);
    final changes = board.exercises.map((e) => LeadChange.of(e, lead)).where((c) => c.isComparable).toList();
    return BoardInsight(
      lead: lead,
      improved: changes.where((c) => c.improved).length,
      comparable: changes.length,
      personalBests: board.exercises.where((e) => e.trend.latestIsPersonalBest).length,
      targetsHit: board.exercises.where((e) => (mutOn(50) ? (e.trend.hitPreviousTarget != true) : (e.trend.hitPreviousTarget == (mutOn(51) ? (false) : (true))))).length,
    );
  }

  /// A new best or a coach target met.
  bool get hasWins => (mutOn(52) ? (personalBests > 0 && targetsHit > 0) : ((mutOn(53) ? (personalBests >= 0) : mutOn(54) ? (personalBests <= 0) : (personalBests > (mutOn(55) ? (1) : (0)))) || (mutOn(56) ? (targetsHit >= 0) : mutOn(57) ? (targetsHit <= 0) : (targetsHit > (mutOn(58) ? (1) : (0))))));

  /// Nothing to compare yet: every exercise was done once.
  bool get isBaseline => (mutOn(59) ? (comparable != 0) : (comparable == (mutOn(60) ? (1) : (0))));
}
