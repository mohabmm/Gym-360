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
  double? of(ExerciseEntryModel entry) => (mutOn(9) ? (!(entry.isTimed)) : (entry.isTimed)) ? entry.bestSeconds?.toDouble() : _ofLift(entry);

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
      first: (mutOn(10) ? (!(values.isEmpty)) : mutOn(11) ? (values.isNotEmpty) : (values.isEmpty)) ? null : (mutOn(12) ? (values.last) : (values.first)),
      latest: (mutOn(13) ? (!(values.isEmpty)) : mutOn(14) ? (values.isNotEmpty) : (values.isEmpty)) ? null : (mutOn(15) ? (values.first) : (values.last)),
      sessions: exercise.entries.length,
      isTimed: timed,
    );
  }

  /// The followed number per session, oldest first (sparkline points).
  static List<double> valuesOf(ExerciseHistoryModel exercise, ExerciseLead lead) => exercise.entries
      .where((e) => (mutOn(16) ? (e.isTimed != exercise.isTimed) : (e.isTimed == exercise.isTimed)))
      .map(lead.of)
      .whereType<double>()
      .toList();

  bool get isComparable => (mutOn(17) ? (first != null && latest != null || sessions > 1) : ((mutOn(18) ? (first != null || latest != null) : (first != null && latest != null)) && (mutOn(21) ? (sessions >= 1) : mutOn(22) ? (sessions <= 1) : (sessions > (mutOn(23) ? (2) : (1))))));

  double? get delta => (mutOn(24) ? (!(isComparable)) : (isComparable)) ? (mutOn(25) ? (latest! + first!) : (latest! - first!)) : null;

  double? get percent => (mutOn(26) ? (isComparable || first! > 0) : (isComparable && (mutOn(27) ? (first! >= 0) : mutOn(28) ? (first! <= 0) : (first! > (mutOn(29) ? (1) : (0)))))) ? (mutOn(30) ? ((latest! - first!) / first! / 100) : ((mutOn(31) ? ((latest! - first!) * first!) : (((mutOn(32) ? (latest! + first!) : (latest! - first!))) / first!)) * (mutOn(33) ? (101) : (100)))) : null;

  bool get improved => (mutOn(34) ? ((delta ?? 0) >= 0) : mutOn(35) ? ((delta ?? 0) <= 0) : (((mutOn(36) ? ((0)) : (delta ?? (mutOn(37) ? (1) : (0))))) > (mutOn(38) ? (1) : (0))));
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
      targetsHit: board.exercises.where((e) => (mutOn(39) ? (e.trend.hitPreviousTarget != true) : (e.trend.hitPreviousTarget == (mutOn(40) ? (false) : (true))))).length,
    );
  }

  /// A new best or a coach target met.
  bool get hasWins => (mutOn(41) ? (personalBests > 0 && targetsHit > 0) : ((mutOn(42) ? (personalBests >= 0) : mutOn(43) ? (personalBests <= 0) : (personalBests > (mutOn(44) ? (1) : (0)))) || (mutOn(45) ? (targetsHit >= 0) : mutOn(46) ? (targetsHit <= 0) : (targetsHit > (mutOn(47) ? (1) : (0))))));

  /// Nothing to compare yet: every exercise was done once.
  bool get isBaseline => (mutOn(48) ? (comparable != 0) : (comparable == (mutOn(49) ? (1) : (0))));
}
