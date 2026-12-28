import 'dart:convert';

import 'package:gymapp_core/gymapp_core.dart';

import 'exercise_history.dart';
import 'exercise_row_draft.dart';

export 'exercise_row_draft.dart';

/// What picking a training day did to the form.
enum DayPick {
  /// Only the label changed (a new day, or nothing to fill).
  labelled,

  /// The exercises were filled from the last time the client trained that day.
  filled,

  /// The exercises of the previous day the form was filled from were taken away (new day, nothing to fill).
  cleared,

  /// The coach typed their own exercises: ask before replacing them.
  needsConfirm,
}

/// The form as it was, so a day pick or a clear can be undone.
class SessionExercisesSnapshot {
  final String? dayLabel;
  final List<ExerciseRowDraft> rows;
  final String? prefill;

  const SessionExercisesSnapshot._(this.dayLabel, this.rows, this.prefill);
}

/// The session form: a day label and the exercises.
///
/// Picking a day the client trained before fills last time's exercises (a ready-made template).
/// The coach can switch days, clear the day or start empty at any time without leaving the screen:
/// exercises still exactly as filled are swapped freely; once the coach changed them, the screen
/// asks first. Every change can be undone with [restore].
class SessionExercisesDraft {
  String? dayLabel;
  final List<ExerciseRowDraft> rows;

  /// The rows as they were filled from a day, to tell a filled template from the coach's own work.
  String? _prefill;

  SessionExercisesDraft({this.dayLabel, List<ExerciseRowDraft>? rows}) : rows = rows ?? [ExerciseRowDraft()];

  /// Rows from the last session of [label] on the client's board; empty when that day is new.
  static List<ExerciseRowDraft> repeatOf(ExerciseProgressModel? board, String label) {
    final day = board?.days.where((d) => d.label == label).firstOrNull;
    if (board == null || day == null) return const [];
    return board.exercisesFor(day).map(ExerciseRowDraft.fromHistory).toList();
  }

  /// What is already saved for [sessionId] on the client's board, in the coach's order; empty
  /// when that session has no exercises yet. Saving replaces a session's exercises, so the form
  /// has to open on these: an exercise done twice in the session comes back twice.
  static List<ExerciseRowDraft> savedFor(ExerciseProgressModel? board, String sessionId) {
    if (board == null) return const [];
    final order = board.sessions.where((s) => s.sessionId == sessionId).firstOrNull?.exerciseKeys ?? const <String>[];
    int rank(ExerciseHistoryModel e) => order.contains(e.key) ? order.indexOf(e.key) : order.length;
    final sorted = [...board.exercises]..sort((a, b) => rank(a).compareTo(rank(b)));
    // An exercise trained twice in the session (warm-up, then working sets) has two entries: both come back.
    return [
      for (final e in sorted)
        for (final entry in e.entries)
          if (entry.sessionId == sessionId) ExerciseRowDraft.fromSaved(e, entry),
    ];
  }

  /// True when [sessionId] already has exercises on the client's board.
  static bool hasSaved(ExerciseProgressModel? board, String sessionId) =>
      board?.exercises.any((e) => e.entries.any((x) => x.sessionId == sessionId)) ?? false;

  /// Opens the form on what is already saved for [sessionId] (its exercises and day label).
  /// False, and nothing changes, when that session has none. The rows count as the coach's own
  /// work: picking a day asks before replacing them.
  bool loadSaved(ExerciseProgressModel? board, String sessionId) {
    final saved = savedFor(board, sessionId);
    if (saved.isEmpty) return false;
    dayLabel = board!.exercises
        .expand((e) => e.entries)
        .where((x) => x.sessionId == sessionId)
        .map((x) => x.dayLabel)
        .whereType<String>()
        .firstOrNull;
    _setRows(saved);
    _prefill = null;
    return true;
  }

  /// The client's own named days (not the presets) the coach can pick again, most recent first.
  static List<String> pastCustomDays(ExerciseProgressModel? board) {
    final days = [...?board?.days.where((d) => d.label != null && !ExerciseDays.presets.containsKey(d.label))];
    days.sort((a, b) => (b.lastTrained ?? DateTime(0)).compareTo(a.lastTrained ?? DateTime(0)));
    return [for (final d in days) d.label!];
  }

  String _fingerprint() => jsonEncode([
        for (final (i, r) in rows.indexed) {...r.toJson(i), 'suggested': r.isSuggested}
      ]);

  /// Rows still exactly as they were filled from a day.
  bool get isUnchangedPrefill => _prefill != null && _fingerprint() == _prefill;

  /// Nothing of the coach's own would be lost by replacing the rows.
  bool get nothingToLose => rows.every((r) => r.isUntouched) || isUnchangedPrefill;

  /// True when there is something to clear.
  bool get canClear => !rows.every((r) => r.isUntouched);

  SessionExercisesSnapshot snapshot() => SessionExercisesSnapshot._(dayLabel, [...rows], _prefill);

  void restore(SessionExercisesSnapshot snap) {
    dayLabel = snap.dayLabel;
    _prefill = snap.prefill;
    rows
      ..clear()
      ..addAll(snap.rows);
  }

  /// Picks [label]: fills last time's exercises unless that would replace the coach's own (then
  /// [DayPick.needsConfirm], and nothing changes); [replace] = the coach agreed.
  DayPick pickDay(ExerciseProgressModel? board, String label, {bool replace = false}) {
    final repeat = repeatOf(board, label);
    if (repeat.isNotEmpty && !replace && !nothingToLose) return DayPick.needsConfirm;
    final wasPrefill = isUnchangedPrefill;
    dayLabel = label;
    if (repeat.isNotEmpty) {
      _suggest(repeat);
      _prefill = _fingerprint();
      return DayPick.filled;
    }
    if (!wasPrefill) return DayPick.labelled;
    startEmpty();
    return DayPick.cleared;
  }

  /// Fills the form with a day of the member's plan (pt.training_plan): its exercises, and its
  /// title as the day label. Same rules as [pickDay]: the coach's own exercises are only
  /// replaced once they agree ([replace]). [history]: where the plan names no weight, the one to
  /// start from today.
  DayPick pickPlanDay(PlanDayModel day,
      {required bool isArabic, bool replace = false, ExerciseHistory history = const ExerciseHistory.none()}) {
    final planned = [
      for (final e in day.exercises)
        if (ExerciseRowDraft.fromPlan(e) case final row) row..fillWeight(history.of(row)?.weightToday)
    ];
    if (planned.isNotEmpty && !replace && !nothingToLose) return DayPick.needsConfirm;
    dayLabel = planDayLabel(day, isArabic);
    if (planned.isEmpty) return DayPick.labelled;
    _suggest(planned);
    _prefill = _fingerprint();
    return DayPick.filled;
  }

  /// Mirrors Session.MaxDayLabelLength on the backend.
  static const int maxDayLabelLength = 40;

  /// The plan day's title as the session's day label (cut to what the API keeps).
  static String planDayLabel(PlanDayModel day, bool isArabic) {
    final title = day.displayTitle(isArabic).trim();
    return title.length > maxDayLabelLength ? title.substring(0, maxDayLabelLength) : title;
  }

  /// No day: the label goes, and so do exercises still exactly as filled from it. True when rows were cleared.
  bool clearDay() {
    dayLabel = null;
    if (!isUnchangedPrefill) return false;
    startEmpty();
    return true;
  }

  /// One blank exercise, no template: the coach writes their own.
  void startEmpty() {
    _setRows([ExerciseRowDraft()]);
    _prefill = null;
  }

  /// Fills the form with what the session may be: nothing of it is saved until the coach says it was done.
  void _suggest(List<ExerciseRowDraft> next) {
    for (final row in next) {
      row.isSuggested = true;
    }
    _setRows(next);
  }

  /// "All of it was done", in one tap.
  void markAllDone() {
    for (final row in rows) {
      row.isSuggested = false;
    }
  }

  /// Exercises the app filled in that the coach has not marked as done.
  int get waiting => rows.where((r) => r.isSuggested).length;

  void _setRows(List<ExerciseRowDraft> next) => rows
    ..clear()
    ..addAll(next);

  /// What is saved: the exercises that were done.
  List<ExerciseRowDraft> get filled => rows.where((r) => r.isDone).toList();

  /// Save is offered as soon as one exercise was done; [firstInvalid] says what still blocks it.
  bool get hasEntries => filled.isNotEmpty;

  ExerciseRowDraft? get firstInvalid => filled.where((r) => !r.isValid).firstOrNull;

  bool get canSave => hasEntries && firstInvalid == null;

  Map<String, dynamic> toJson() => {
        // The API reads null as "leave the day as it is" and an empty text as "no day".
        'dayLabel': dayLabel ?? '',
        'items': [for (final (i, row) in filled.indexed) row.toJson(i)],
      };
}
