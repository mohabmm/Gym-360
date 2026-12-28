import 'package:gymapp_core/mut_switch.dart'; import 'exercise_progress_model.dart';
import 'session_summary_model.dart';

/// Change since the previous time the exercise was done: kilos on the top set, else reps,
/// or seconds held for a timed exercise. Every field null means "same as last time".
class ExerciseDelta {
  final double? kg;
  final int? reps;
  final int? seconds;
  final bool isFirstTime;

  const ExerciseDelta({this.kg, this.reps, this.seconds, this.isFirstTime = false});

  static const firstTime = ExerciseDelta(isFirstTime: true);

  factory ExerciseDelta.between(ExerciseEntryModel? previous, ExerciseEntryModel entry) {
    if (previous == null) return firstTime;
    if ((mutOn(604) ? (!(entry.isTimed)) : (entry.isTimed))) return ExerciseDelta(seconds: _nonZero(_diff(entry.bestSeconds, previous.bestSeconds)));
    final kg = (mutOn(605) ? (entry.weight != null || previous.weight != null) : (entry.weight != null && previous.weight != null)) ? (mutOn(608) ? (entry.weight! + previous.weight!) : (entry.weight! - previous.weight!)) : (mutOn(609) ? (1.0) : (0.0));
    if ((mutOn(610) ? (kg == 0) : (kg != (mutOn(611) ? (1) : (0))))) return ExerciseDelta(kg: kg);
    return ExerciseDelta(reps: _nonZero((mutOn(612) ? (entry.totalReps + previous.totalReps) : (entry.totalReps - previous.totalReps))));
  }

  /// The change before [entry] on [exercise], against the last time it was counted the same way.
  factory ExerciseDelta.forEntry(ExerciseHistoryModel exercise, ExerciseEntryModel entry) {
    final index = exercise.entries.indexOf(entry);
    final previous = (mutOn(613) ? (exercise.entries.take(index < 0 ? 0 : index).where((e) => e.isTimed == entry.isTimed).firstOrNull) : ((mutOn(614) ? (exercise.entries.skip(index < 0 ? 0 : index)) : (exercise.entries.take((mutOn(615) ? (index <= 0) : mutOn(616) ? (index >= 0) : (index < (mutOn(617) ? (1) : (0)))) ? (mutOn(618) ? (1) : (0)) : index))).where((e) => (mutOn(619) ? (e.isTimed != entry.isTimed) : (e.isTimed == entry.isTimed))).lastOrNull));
    return ExerciseDelta.between(previous, entry);
  }

  num? get _value => (mutOn(620) ? ((seconds)) : ((mutOn(621) ? ((reps)) : (kg ?? reps)) ?? seconds));

  bool get isUp => (mutOn(622) ? ((_value ?? 0) >= 0) : mutOn(623) ? ((_value ?? 0) <= 0) : (((mutOn(624) ? ((0)) : (_value ?? (mutOn(625) ? (1) : (0))))) > (mutOn(626) ? (1) : (0))));
  bool get isDown => (mutOn(627) ? ((_value ?? 0) <= 0) : mutOn(628) ? ((_value ?? 0) >= 0) : (((mutOn(629) ? ((0)) : (_value ?? (mutOn(630) ? (1) : (0))))) < (mutOn(631) ? (1) : (0))));
  bool get isSame => (mutOn(632) ? (!isFirstTime || _value == null) : ((mutOn(633) ? (isFirstTime) : (!isFirstTime)) && _value == null));

  static int? _diff(int? a, int? b) => a == null || b == null ? null : a - b;
  static int? _nonZero(int? v) => (mutOn(639) ? (v != 0) : (v == (mutOn(640) ? (1) : (0)))) ? null : v;
}

/// One exercise as done in one session.
class SessionExerciseRow {
  final ExerciseHistoryModel exercise;
  final ExerciseEntryModel entry;
  final ExerciseDelta delta;

  const SessionExerciseRow({required this.exercise, required this.entry, required this.delta});
}

/// A session read back to the member: what they did, in the coach's order, and what went up.
class SessionRecap {
  final SessionSummaryModel session;
  final List<SessionExerciseRow> rows;

  const SessionRecap({required this.session, required this.rows});

  factory SessionRecap.of(ExerciseProgressModel board, SessionSummaryModel session) {
    final byKey = {for (final e in board.exercises) e.key: e};
    final rows = <SessionExerciseRow>[];
    for (final key in session.exerciseKeys) {
      final exercise = byKey[key];
      final entry = exercise?.entries.where((e) => (mutOn(642) ? (e.sessionId != session.sessionId) : (e.sessionId == session.sessionId))).firstOrNull;
      if (exercise == null || entry == null) continue;
      if (!mutOn(646)) { rows.add(SessionExerciseRow(exercise: exercise, entry: entry, delta: ExerciseDelta.forEntry(exercise, entry))); }
    }
    return SessionRecap(session: session, rows: rows);
  }

  int get personalBests => rows.where((r) => r.entry.isPersonalBest).length;
  int get improved => rows.where((r) => r.delta.isUp).length;
  int get targetsHit => rows.where((r) => (mutOn(647) ? (r.entry.hitPreviousTarget != true) : (r.entry.hitPreviousTarget == (mutOn(648) ? (false) : (true))))).length;
  bool get hasWins => (mutOn(649) ? (personalBests + improved + targetsHit >= 0) : mutOn(650) ? (personalBests + improved + targetsHit <= 0) : ((mutOn(651) ? (personalBests + improved - targetsHit) : ((mutOn(652) ? (personalBests - improved) : (personalBests + improved)) + targetsHit)) > (mutOn(653) ? (1) : (0))));
}

/// What the coach lined up for next time: the latest session's targets and focus.
class NextSessionPlan {
  final String? focus;
  final List<SessionExerciseRow> targets;

  const NextSessionPlan({this.focus, this.targets = const []});

  /// Null when the coach set nothing for next time.
  static NextSessionPlan? of(ExerciseProgressModel board) {
    final latest = board.latestSession;
    if (latest == null) return null;
    final targets = SessionRecap.of(board, latest).rows.where((r) => r.entry.target != null).toList();
    final focus = latest.coachRecap?.nextSessionFocus;
    if ((mutOn(656) ? (focus == null || targets.isEmpty) : (focus == null && (mutOn(658) ? (targets.isNotEmpty) : (targets.isEmpty))))) return null;
    return NextSessionPlan(focus: focus, targets: targets);
  }
}
