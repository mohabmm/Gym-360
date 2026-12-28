import 'dart:convert';

import 'package:gymapp_core/gymapp_core.dart';

/// What stops one exercise from being saved.
enum ExerciseRowIssue { missingName, missingSets }

/// One set as the member did it, as typed: reps (reps exercise) or time (timed exercise), kg optional,
/// and the coach's own note on that set.
class SetDraft {
  /// Mirrors ExerciseSetEntry.MaxNoteLength on the backend.
  static const int maxNoteLength = 200;

  String reps;
  String time;
  double? weight;
  String note;

  SetDraft({this.reps = '', this.time = '', this.weight, this.note = ''});

  /// The next set starts from this one's numbers; the note is about this set only.
  SetDraft copy() => SetDraft(reps: reps, time: time, weight: weight);

  bool get isEmpty => reps.trim().isEmpty && time.trim().isEmpty && weight == null && note.trim().isEmpty;

  int? get repsValue => int.tryParse(reps.trim());

  int? get seconds => SetDraft.parseSeconds(time);

  bool isDone(ExerciseMeasure measure) {
    final value = measure == ExerciseMeasure.time ? seconds : repsValue;
    final max = measure == ExerciseMeasure.time ? ExerciseRowDraft.maxSeconds : ExerciseRowDraft.maxReps;
    return value != null && value >= 1 && value <= max;
  }

  Map<String, dynamic> toJson(ExerciseMeasure measure) => {
        'reps': measure == ExerciseMeasure.reps ? repsValue : null,
        'seconds': measure == ExerciseMeasure.time ? seconds : null,
        'weight': weight,
        'note': note.trim().isEmpty ? null : note.trim(),
      };

  /// "45" → 45 s, "1:30" → 90 s; Arabic digits accepted. Null when it is not a time.
  static int? parseSeconds(String text) {
    final parts = ExerciseRowDraft.westernDigits(text.trim()).split(':');
    if (parts.length > 2 || parts.any((p) => p.isEmpty)) return null;
    final numbers = parts.map(int.tryParse).toList();
    if (numbers.contains(null)) return null;
    return parts.length == 1 ? numbers[0] : numbers[0]! * 60 + numbers[1]!;
  }

  /// 45 → "45", 90 → "1:30" — how a time is shown back in the field.
  static String formatSeconds(int seconds) =>
      seconds < 60 ? '$seconds' : '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

/// Where an exercise's name came from, so its Arabic name and library link are saved with it.
/// A row filled from a plan or from history brings no library id: the history joins sessions by that
/// id or else by name, so adding one now would split the exercise from its earlier sessions.
class ExerciseNameSource {
  final String name;
  final String? nameAr;
  final String? exerciseId;

  const ExerciseNameSource(this.name, {this.nameAr, this.exerciseId});

  Map<String, dynamic> toJson() => {
        if (nameAr != null) 'exerciseNameAr': nameAr,
        if (exerciseId != null) 'exerciseId': exerciseId,
      };
}

/// One exercise the coach is recording (mutable while the form is open): how it is counted and
/// each set as done — "12×60 · 10×70 · 8×80" or a plank's "0:45 · 0:40".
class ExerciseRowDraft {
  static const int defaultSets = 3;

  /// Mirror the API limits (ExerciseSetEntry on the backend).
  static const int maxSets = 10;
  static const int maxReps = 999;
  static const int maxSeconds = 999;

  String name;
  ExerciseMeasure measure;
  final List<SetDraft> sets;
  String notes;
  int? targetSets;
  String targetReps;
  double? targetWeight;
  int? targetSeconds;

  /// The library exercise (or saved log) [name] came from; dropped once the coach renames it.
  ExerciseNameSource? source;

  ExerciseRowDraft({
    this.name = '',
    this.measure = ExerciseMeasure.reps,
    List<SetDraft>? sets,
    this.notes = '',
    this.targetSets,
    this.targetReps = '',
    this.targetWeight,
    this.targetSeconds,
    this.source,
  }) : sets = sets ?? List.generate(defaultSets, (_) => SetDraft());

  /// The name as the coach's app writes it: in Arabic when the exercise it came from has one.
  String shownName({required bool isArabic}) => isArabic ? _arabicName ?? name : name;

  /// What the coach typed over the name. The Arabic name typed whole again is the same exercise, so
  /// it stays joined to its earlier sessions.
  void rename(String typed) {
    final from = source;
    name = from != null && from.nameAr != null && typed.trim() == from.nameAr!.trim() ? from.name : typed;
  }

  String? get _arabicName {
    final from = source;
    return from != null && from.name == name.trim() && (from.nameAr ?? '').trim().isNotEmpty ? from.nameAr : null;
  }

  /// Legacy text form: "10,8,8" over [count] sets at one [weight].
  factory ExerciseRowDraft.fromReps({String name = '', int count = defaultSets, String reps = '', double? weight}) =>
      ExerciseRowDraft(
        name: name,
        sets: [for (final r in expandReps(reps, count)) SetDraft(reps: r, weight: weight)],
      );

  /// Last time's sets, moved toward the coach's target for today when one was set.
  factory ExerciseRowDraft.fromHistory(ExerciseHistoryModel exercise) {
    final latest = exercise.latest;
    final row = ExerciseRowDraft(
      name: exercise.name,
      measure: latest?.measure ?? ExerciseMeasure.reps,
      sets: latest == null ? null : _setsOf(latest),
      source: ExerciseNameSource(exercise.name, nameAr: exercise.nameAr),
    );
    final target = exercise.nextTarget;
    if (target != null) row._applyTarget(target);
    return row;
  }

  /// A planned exercise as the coach is about to do it: the plan's sets, reps (a range keeps
  /// its lower bound), time and weight filled in, ready to confirm or adjust.
  factory ExerciseRowDraft.fromPlan(PlanExerciseModel exercise) {
    final timed = exercise.isTimed;
    final reps = expandReps(exercise.reps ?? '', exercise.sets);
    return ExerciseRowDraft(
      name: exercise.name,
      measure: timed ? ExerciseMeasure.time : ExerciseMeasure.reps,
      sets: [
        for (final r in reps)
          SetDraft(
            reps: timed ? '' : r,
            time: timed ? SetDraft.formatSeconds(exercise.seconds!) : '',
            weight: exercise.targetWeightKg,
          ),
      ],
      source: ExerciseNameSource(exercise.name, nameAr: exercise.nameAr),
    );
  }

  /// An exercise already saved on this session, exactly as saved: a save sends the whole list again.
  factory ExerciseRowDraft.fromLog(SessionExerciseLogModel log, {ExerciseTargetModel? target}) => ExerciseRowDraft(
        name: log.exerciseName,
        measure: ExerciseMeasure.parse(log.measure),
        sets: log.setEntries.isEmpty
            ? [for (final r in expandReps(log.reps, log.sets)) SetDraft(reps: r, weight: log.weight)]
            : [
                for (final s in log.setEntries.take(maxSets))
                  SetDraft(
                    reps: s.reps?.toString() ?? '',
                    time: s.seconds == null ? '' : SetDraft.formatSeconds(s.seconds!),
                    weight: s.weight,
                    note: s.note ?? '',
                  ),
              ],
        notes: log.notes ?? '',
        targetSets: target?.sets,
        targetReps: target?.reps ?? '',
        targetWeight: target?.weight,
        targetSeconds: target?.seconds,
        source: ExerciseNameSource(log.exerciseName, nameAr: log.exerciseNameAr, exerciseId: log.exerciseId),
      );

  /// An exercise exactly as it was saved for a session (sets with their notes, the note and the
  /// next target), so the coach edits it instead of typing it again.
  factory ExerciseRowDraft.fromSaved(ExerciseHistoryModel exercise, ExerciseEntryModel entry) {
    final target = entry.target;
    return ExerciseRowDraft(
      name: exercise.name,
      measure: entry.measure,
      sets: _setsOf(entry, withNotes: true),
      notes: entry.notes?.trim() ?? '',
      targetSets: target?.sets,
      targetReps: target?.reps?.trim() ?? '',
      targetWeight: target?.weight,
      targetSeconds: target?.seconds,
      source: ExerciseNameSource(exercise.name, nameAr: exercise.nameAr),
    );
  }

  static List<SetDraft> _setsOf(ExerciseEntryModel entry, {bool withNotes = false}) {
    if (entry.setEntries.isEmpty) {
      return [for (final r in expandReps(entry.reps, entry.sets)) SetDraft(reps: r, weight: entry.weight)];
    }
    return [
      for (final s in entry.setEntries.take(maxSets))
        SetDraft(
          reps: s.reps?.toString() ?? '',
          time: s.seconds == null ? '' : SetDraft.formatSeconds(s.seconds!),
          weight: s.weight,
          note: withNotes ? (s.note ?? '') : '',
        ),
    ];
  }

  void _applyTarget(ExerciseTargetModel target) {
    if (target.sets != null) setCount = target.sets!;
    final reps = _leadingDigits(westernDigits(target.reps ?? ''));
    final seconds = target.seconds;
    final topWeight = _topWeight;
    for (final s in sets) {
      if (reps.isNotEmpty) s.reps = reps;
      if (seconds != null) s.time = SetDraft.formatSeconds(seconds);
      // The target weight is the top set's: raise the heaviest sets (all of them when every set was equal).
      if (target.weight != null && (s.weight == topWeight || s.weight == null)) s.weight = target.weight;
    }
  }

  double? get _topWeight =>
      sets.map((s) => s.weight).whereType<double>().fold<double?>(null, (a, b) => a == null || b > a ? b : a);

  /// "10,8,8" with 3 sets → [10, 8, 8]; "12" with 3 sets → [12, 12, 12]. A shorter list is
  /// padded with its last value; a range ("8-12") keeps its lower bound.
  static List<String> expandReps(String reps, int count) {
    final n = count.clamp(1, maxSets);
    final values =
        westernDigits(reps).split(',').map((r) => _leadingDigits(r.trim())).where((r) => r.isNotEmpty).toList();
    final fill = values.isEmpty ? '' : values.last;
    return [for (var i = 0; i < n; i++) i < values.length ? values[i] : fill];
  }

  /// "١٠،٨" → "10,8": Arabic-Indic digits and the Arabic comma, as an Arabic keyboard types them.
  static String westernDigits(String text) =>
      text.replaceAll('،', ',').replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x0660}');

  static String _leadingDigits(String text) => RegExp(r'^\d+').stringMatch(text) ?? '';

  int get setCount => sets.length;

  /// Adds or drops sets from the end; a new set repeats the previous one (reps, time and kg).
  set setCount(int value) {
    final count = value.clamp(1, maxSets);
    while (sets.length > count) {
      sets.removeLast();
    }
    while (sets.length < count) {
      sets.add(sets.isEmpty ? SetDraft() : sets.last.copy());
    }
  }

  /// 1-based numbers of the sets still missing their reps (or time).
  List<int> get setsMissing => [
        for (final (i, s) in sets.indexed)
          if (!s.isDone(measure)) i + 1,
      ];

  /// Nothing typed at all: skipped on save instead of blocking it.
  bool get isUntouched => name.trim().isEmpty && sets.every((s) => s.isEmpty) && notes.trim().isEmpty;

  ExerciseRowIssue? get issue {
    if (name.trim().isEmpty) return ExerciseRowIssue.missingName;
    if (setsMissing.isNotEmpty) return ExerciseRowIssue.missingSets;
    return null;
  }

  bool get isValid => issue == null;

  bool get isTimed => measure == ExerciseMeasure.time;

  bool get hasTarget =>
      targetSets != null || targetReps.trim().isNotEmpty || targetWeight != null || targetSeconds != null;

  /// The legacy reps text the API also keeps: "12,10,8", or "12" when every set matched.
  String get summaryReps {
    final values = sets.map((s) => isTimed ? '${s.seconds ?? 0}s' : '${s.repsValue ?? 0}').toList();
    return values.toSet().length == 1 ? values.first : values.join(',');
  }

  Map<String, dynamic> toJson(int orderIndex) => {
        'exerciseName': name.trim(),
        if (source case final s? when s.name == name.trim()) ...s.toJson(),
        'orderIndex': orderIndex,
        'measure': measure.name,
        'setEntries': [for (final s in sets) s.toJson(measure)],
        'sets': setCount,
        'reps': summaryReps,
        'weight': _topWeight,
        'notes': notes.trim().isEmpty ? null : notes.trim(),
        'target': hasTarget ? _targetJson() : null,
      };

  Map<String, dynamic> _targetJson() => {
        'sets': targetSets,
        'reps': isTimed || targetReps.trim().isEmpty ? null : westernDigits(targetReps.trim()),
        'weight': targetWeight,
        'seconds': isTimed ? targetSeconds : null,
      };
}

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

  String _fingerprint() => jsonEncode([for (final (i, r) in rows.indexed) r.toJson(i)]);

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
      _setRows(repeat);
      _prefill = _fingerprint();
      return DayPick.filled;
    }
    if (!wasPrefill) return DayPick.labelled;
    startEmpty();
    return DayPick.cleared;
  }

  /// Fills the form with a day of the member's plan (pt.training_plan): its exercises, and its
  /// title as the day label. Same rules as [pickDay]: the coach's own exercises are only
  /// replaced once they agree ([replace]).
  DayPick pickPlanDay(PlanDayModel day, {required bool isArabic, bool replace = false}) {
    final planned = [for (final e in day.exercises) ExerciseRowDraft.fromPlan(e)];
    if (planned.isNotEmpty && !replace && !nothingToLose) return DayPick.needsConfirm;
    dayLabel = planDayLabel(day, isArabic);
    if (planned.isEmpty) return DayPick.labelled;
    _setRows(planned);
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

  void _setRows(List<ExerciseRowDraft> next) => rows
    ..clear()
    ..addAll(next);

  List<ExerciseRowDraft> get filled => rows.where((r) => !r.isUntouched).toList();

  /// Save is offered as soon as anything was typed; [firstInvalid] says what still blocks it.
  bool get hasEntries => filled.isNotEmpty;

  ExerciseRowDraft? get firstInvalid => filled.where((r) => !r.isValid).firstOrNull;

  bool get canSave => hasEntries && firstInvalid == null;

  Map<String, dynamic> toJson() => {
        // The API reads null as "leave the day as it is" and an empty text as "no day".
        'dayLabel': dayLabel ?? '',
        'items': [for (final (i, row) in filled.indexed) row.toJson(i)],
      };
}
