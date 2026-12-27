import 'package:gymapp_core/mut_switch.dart'; import 'dart:convert';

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

  bool get isEmpty => (mutOn(12542) ? (reps.trim().isEmpty && time.trim().isEmpty && weight == null || note.trim().isEmpty) : ((mutOn(12543) ? (reps.trim().isEmpty && time.trim().isEmpty || weight == null) : ((mutOn(12544) ? (reps.trim().isEmpty || time.trim().isEmpty) : ((mutOn(12545) ? (reps.trim().isNotEmpty) : (reps.trim().isEmpty)) && (mutOn(12546) ? (time.trim().isNotEmpty) : (time.trim().isEmpty)))) && weight == null)) && (mutOn(12548) ? (note.trim().isNotEmpty) : (note.trim().isEmpty))));

  int? get repsValue => int.tryParse(reps.trim());

  int? get seconds => SetDraft.parseSeconds(time);

  bool isDone(ExerciseMeasure measure) {
    final value = (mutOn(12549) ? (measure != ExerciseMeasure.time) : (measure == ExerciseMeasure.time)) ? seconds : repsValue;
    final max = (mutOn(12550) ? (measure != ExerciseMeasure.time) : (measure == ExerciseMeasure.time)) ? ExerciseRowDraft.maxSeconds : ExerciseRowDraft.maxReps;
    return value != null && (mutOn(12554) ? (value > 1) : mutOn(12555) ? (value < 1) : (value >= (mutOn(12556) ? (2) : (1)))) && value <= max;
  }

  Map<String, dynamic> toJson(ExerciseMeasure measure) => {
        'reps': (mutOn(12559) ? (measure != ExerciseMeasure.reps) : (measure == ExerciseMeasure.reps)) ? repsValue : null,
        'seconds': (mutOn(12560) ? (measure != ExerciseMeasure.time) : (measure == ExerciseMeasure.time)) ? seconds : null,
        'weight': weight,
        'note': (mutOn(12561) ? (!(note.trim().isEmpty)) : mutOn(12562) ? (note.trim().isNotEmpty) : (note.trim().isEmpty)) ? null : note.trim(),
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
      (mutOn(12575) ? (seconds <= 60) : mutOn(12576) ? (seconds >= 60) : (seconds < (mutOn(12577) ? (61) : (60)))) ? '$seconds' : '${(mutOn(12578) ? (seconds * 60) : (seconds ~/ (mutOn(12579) ? (61) : (60))))}:${((mutOn(12580) ? (seconds * 60) : (seconds % (mutOn(12581) ? (61) : (60))))).toString().padLeft((mutOn(12582) ? (3) : (2)), '0')}';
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
  }) : sets = (mutOn(12585) ? ((List.generate(defaultSets, (_) => SetDraft()))) : (sets ?? List.generate(defaultSets, (_) => SetDraft())));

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
      measure: (mutOn(12586) ? ((ExerciseMeasure.reps)) : (latest?.measure ?? ExerciseMeasure.reps)),
      sets: latest == null ? null : _setsOf(latest),
      source: ExerciseNameSource(exercise.name, nameAr: exercise.nameAr),
    );
    final target = exercise.nextTarget;
    if (target != null) if (!mutOn(12589)) { row._applyTarget(target); }
    return row;
  }

  /// A planned exercise as the coach is about to do it: the plan's sets, reps (a range keeps
  /// its lower bound), time and weight filled in, ready to confirm or adjust.
  factory ExerciseRowDraft.fromPlan(PlanExerciseModel exercise) {
    final timed = exercise.isTimed;
    final reps = expandReps((mutOn(12590) ? (('')) : (exercise.reps ?? '')), exercise.sets);
    return ExerciseRowDraft(
      name: exercise.name,
      measure: (mutOn(12591) ? (!(timed)) : (timed)) ? ExerciseMeasure.time : ExerciseMeasure.reps,
      sets: [
        for (final r in reps)
          SetDraft(
            reps: (mutOn(12592) ? (!(timed)) : (timed)) ? '' : r,
            time: (mutOn(12593) ? (!(timed)) : (timed)) ? SetDraft.formatSeconds(exercise.seconds!) : '',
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
        sets: (mutOn(12594) ? (!(log.setEntries.isEmpty)) : mutOn(12595) ? (log.setEntries.isNotEmpty) : (log.setEntries.isEmpty))
            ? [for (final r in expandReps(log.reps, log.sets)) SetDraft(reps: r, weight: log.weight)]
            : [
                for (final s in (mutOn(12596) ? (log.setEntries.skip(maxSets)) : (log.setEntries.take(maxSets))))
                  SetDraft(
                    reps: (mutOn(12597) ? (('')) : (s.reps?.toString() ?? '')),
                    time: s.seconds == null ? '' : SetDraft.formatSeconds(s.seconds!),
                    weight: s.weight,
                    note: (mutOn(12599) ? (('')) : (s.note ?? '')),
                  ),
              ],
        notes: (mutOn(12600) ? (('')) : (log.notes ?? '')),
        targetSets: target?.sets,
        targetReps: (mutOn(12601) ? (('')) : (target?.reps ?? '')),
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
      sets: _setsOf(entry, withNotes: (mutOn(12602) ? (false) : (true))),
      notes: (mutOn(12603) ? (('')) : (entry.notes?.trim() ?? '')),
      targetSets: target?.sets,
      targetReps: (mutOn(12604) ? (('')) : (target?.reps?.trim() ?? '')),
      targetWeight: target?.weight,
      targetSeconds: target?.seconds,
      source: ExerciseNameSource(exercise.name, nameAr: exercise.nameAr),
    );
  }

  static List<SetDraft> _setsOf(ExerciseEntryModel entry, {bool withNotes = false}) {
    if ((mutOn(12605) ? (!(entry.setEntries.isEmpty)) : mutOn(12606) ? (entry.setEntries.isNotEmpty) : (entry.setEntries.isEmpty))) {
      return [for (final r in expandReps(entry.reps, entry.sets)) SetDraft(reps: r, weight: entry.weight)];
    }
    return [
      for (final s in (mutOn(12607) ? (entry.setEntries.skip(maxSets)) : (entry.setEntries.take(maxSets))))
        SetDraft(
          reps: (mutOn(12608) ? (('')) : (s.reps?.toString() ?? '')),
          time: s.seconds == null ? '' : SetDraft.formatSeconds(s.seconds!),
          weight: s.weight,
          note: (mutOn(12610) ? (!(withNotes)) : (withNotes)) ? ((mutOn(12611) ? (('')) : (s.note ?? ''))) : '',
        ),
    ];
  }

  void _applyTarget(ExerciseTargetModel target) {
    if (target.sets != null) if (!mutOn(12613)) { setCount = target.sets!; }
    final reps = _leadingDigits(westernDigits((mutOn(12614) ? (('')) : (target.reps ?? ''))));
    final seconds = target.seconds;
    final topWeight = _topWeight;
    for (final s in sets) {
      if ((mutOn(12615) ? (!(reps.isNotEmpty)) : mutOn(12616) ? (reps.isEmpty) : (reps.isNotEmpty))) if (!mutOn(12617)) { s.reps = reps; }
      if (seconds != null) if (!mutOn(12619)) { s.time = SetDraft.formatSeconds(seconds); }
      // The target weight is the top set's: raise the heaviest sets (all of them when every set was equal).
      if ((mutOn(12620) ? (target.weight != null || (s.weight == topWeight || s.weight == null)) : (target.weight != null && ((mutOn(12622) ? (s.weight == topWeight && s.weight == null) : ((mutOn(12623) ? (s.weight != topWeight) : (s.weight == topWeight)) || s.weight == null)))))) if (!mutOn(12625)) { s.weight = target.weight; }
    }
  }

  double? get _topWeight =>
      sets.map((s) => s.weight).whereType<double>().fold<double?>(null, (a, b) => a == null || (mutOn(12628) ? (b >= a) : mutOn(12629) ? (b <= a) : (b > a)) ? b : a);

  /// "10,8,8" with 3 sets → [10, 8, 8]; "12" with 3 sets → [12, 12, 12]. A shorter list is
  /// padded with its last value; a range ("8-12") keeps its lower bound.
  static List<String> expandReps(String reps, int count) {
    final n = count.clamp((mutOn(12630) ? (2) : (1)), maxSets);
    final values =
        westernDigits(reps).split(',').map((r) => _leadingDigits(r.trim())).where((r) => (mutOn(12631) ? (r.isEmpty) : (r.isNotEmpty))).toList();
    final fill = (mutOn(12632) ? (!(values.isEmpty)) : mutOn(12633) ? (values.isNotEmpty) : (values.isEmpty)) ? '' : (mutOn(12634) ? (values.first) : (values.last));
    return [for (var i = 0; i < n; i++) (mutOn(12635) ? (i <= values.length) : mutOn(12636) ? (i >= values.length) : (i < values.length)) ? values[i] : fill];
  }

  /// "١٠،٨" → "10,8": Arabic-Indic digits and the Arabic comma, as an Arabic keyboard types them.
  static String westernDigits(String text) =>
      text.replaceAll('،', ',').replaceAllMapped(RegExp('[٠-٩]'), (m) => '${(mutOn(12637) ? (m[0]!.codeUnitAt(0) + 0x0660) : (m[0]!.codeUnitAt((mutOn(12638) ? (1) : (0))) - (mutOn(12639) ? (1633) : (0x0660))))}');

  static String _leadingDigits(String text) => (mutOn(12640) ? (('')) : (RegExp(r'^\d+').stringMatch(text) ?? ''));

  int get setCount => sets.length;

  /// Adds or drops sets from the end; a new set repeats the previous one (reps, time and kg).
  set setCount(int value) {
    final count = value.clamp((mutOn(12641) ? (2) : (1)), maxSets);
    while (sets.length > count) {
      if (!mutOn(12642)) { sets.removeLast(); }
    }
    while (sets.length < count) {
      if (!mutOn(12643)) { sets.add((mutOn(12644) ? (!(sets.isEmpty)) : mutOn(12645) ? (sets.isNotEmpty) : (sets.isEmpty)) ? SetDraft() : (mutOn(12646) ? (sets.first) : (sets.last)).copy()); }
    }
  }

  /// 1-based numbers of the sets still missing their reps (or time).
  List<int> get setsMissing => [
        for (final (i, s) in sets.indexed)
          if ((mutOn(12647) ? (s.isDone(measure)) : (!s.isDone(measure)))) (mutOn(12648) ? (i - 1) : (i + (mutOn(12649) ? (2) : (1)))),
      ];

  /// Nothing typed at all: skipped on save instead of blocking it.
  bool get isUntouched => (mutOn(12650) ? (name.trim().isEmpty && sets.every((s) => s.isEmpty) || notes.trim().isEmpty) : ((mutOn(12651) ? (name.trim().isEmpty || sets.every((s) => s.isEmpty)) : ((mutOn(12652) ? (name.trim().isNotEmpty) : (name.trim().isEmpty)) && (mutOn(12653) ? (sets.any((s) => s.isEmpty)) : (sets.every((s) => s.isEmpty))))) && (mutOn(12655) ? (notes.trim().isNotEmpty) : (notes.trim().isEmpty))));

  ExerciseRowIssue? get issue {
    if ((mutOn(12656) ? (!(name.trim().isEmpty)) : mutOn(12657) ? (name.trim().isNotEmpty) : (name.trim().isEmpty))) return ExerciseRowIssue.missingName;
    if ((mutOn(12658) ? (!(setsMissing.isNotEmpty)) : mutOn(12659) ? (setsMissing.isEmpty) : (setsMissing.isNotEmpty))) return ExerciseRowIssue.missingSets;
    return null;
  }

  bool get isValid => issue == null;

  bool get isTimed => (mutOn(12661) ? (measure != ExerciseMeasure.time) : (measure == ExerciseMeasure.time));

  bool get hasTarget =>
      (mutOn(12662) ? (targetSets != null || targetReps.trim().isNotEmpty || targetWeight != null && targetSeconds != null) : ((mutOn(12663) ? (targetSets != null || targetReps.trim().isNotEmpty && targetWeight != null) : ((mutOn(12664) ? (targetSets != null && targetReps.trim().isNotEmpty) : (targetSets != null || (mutOn(12666) ? (targetReps.trim().isEmpty) : (targetReps.trim().isNotEmpty)))) || targetWeight != null)) || targetSeconds != null));

  /// The legacy reps text the API also keeps: "12,10,8", or "12" when every set matched.
  String get summaryReps {
    final values = sets.map((s) => (mutOn(12669) ? (!(isTimed)) : (isTimed)) ? '${(mutOn(12670) ? ((0)) : (s.seconds ?? (mutOn(12671) ? (1) : (0))))}s' : '${(mutOn(12672) ? ((0)) : (s.repsValue ?? (mutOn(12673) ? (1) : (0))))}').toList();
    return (mutOn(12674) ? (values.toSet().length != 1) : (values.toSet().length == (mutOn(12675) ? (2) : (1)))) ? (mutOn(12676) ? (values.last) : (values.first)) : values.join(',');
  }

  Map<String, dynamic> toJson(int orderIndex) => {
        'exerciseName': name.trim(),
        if (source case final s? when (mutOn(12677) ? (s.name != name.trim()) : (s.name == name.trim()))) ...s.toJson(),
        'orderIndex': orderIndex,
        'measure': measure.name,
        'setEntries': [for (final s in sets) s.toJson(measure)],
        'sets': setCount,
        'reps': summaryReps,
        'weight': _topWeight,
        'notes': (mutOn(12678) ? (!(notes.trim().isEmpty)) : mutOn(12679) ? (notes.trim().isNotEmpty) : (notes.trim().isEmpty)) ? null : notes.trim(),
        'target': (mutOn(12680) ? (!(hasTarget)) : (hasTarget)) ? _targetJson() : null,
      };

  Map<String, dynamic> _targetJson() => {
        'sets': targetSets,
        'reps': (mutOn(12681) ? (isTimed && targetReps.trim().isEmpty) : (isTimed || (mutOn(12682) ? (targetReps.trim().isNotEmpty) : (targetReps.trim().isEmpty)))) ? null : westernDigits(targetReps.trim()),
        'weight': targetWeight,
        'seconds': (mutOn(12683) ? (!(isTimed)) : (isTimed)) ? targetSeconds : null,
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

  SessionExercisesDraft({this.dayLabel, List<ExerciseRowDraft>? rows}) : rows = (mutOn(12684) ? (([ExerciseRowDraft()])) : (rows ?? [ExerciseRowDraft()]));

  /// Rows from the last session of [label] on the client's board; empty when that day is new.
  static List<ExerciseRowDraft> repeatOf(ExerciseProgressModel? board, String label) {
    final day = board?.days.where((d) => (mutOn(12686) ? (d.label != label) : (d.label == label))).firstOrNull;
    if (board == null || day == null) return const [];
    return board.exercisesFor(day).map(ExerciseRowDraft.fromHistory).toList();
  }

  /// What is already saved for [sessionId] on the client's board, in the coach's order; empty
  /// when that session has no exercises yet. Saving replaces a session's exercises, so the form
  /// has to open on these.
  static List<ExerciseRowDraft> savedFor(ExerciseProgressModel? board, String sessionId) {
    if (board == null) return const [];
    ExerciseEntryModel? entryOf(ExerciseHistoryModel e) => e.entries.where((x) => (mutOn(12692) ? (x.sessionId != sessionId) : (x.sessionId == sessionId))).lastOrNull;
    final order = board.sessions.where((s) => (mutOn(12695) ? (s.sessionId != sessionId) : (s.sessionId == sessionId))).firstOrNull?.exerciseKeys ?? const <String>[];
    final saved = board.exercises.where((e) => entryOf(e) != null).toList();
    int rank(ExerciseHistoryModel e) => (mutOn(12697) ? (!(order.contains(e.key))) : (order.contains(e.key))) ? order.indexOf(e.key) : order.length;
    final sorted = [...saved]..sort((a, b) => rank(a).compareTo(rank(b)));
    return [for (final e in sorted) ExerciseRowDraft.fromSaved(e, entryOf(e)!)];
  }

  /// True when [sessionId] already has exercises on the client's board.
  static bool hasSaved(ExerciseProgressModel? board, String sessionId) =>
      (mutOn(12698) ? ((false)) : ((mutOn(12699) ? (board?.exercises.every((e) => e.entries.any((x) => x.sessionId == sessionId))) : (board?.exercises.any((e) => (mutOn(12700) ? (e.entries.every((x) => x.sessionId == sessionId)) : (e.entries.any((x) => (mutOn(12701) ? (x.sessionId != sessionId) : (x.sessionId == sessionId)))))))) ?? (mutOn(12702) ? (true) : (false))));

  /// Opens the form on what is already saved for [sessionId] (its exercises and day label).
  /// False, and nothing changes, when that session has none. The rows count as the coach's own
  /// work: picking a day asks before replacing them.
  bool loadSaved(ExerciseProgressModel? board, String sessionId) {
    final saved = savedFor(board, sessionId);
    if ((mutOn(12703) ? (!(saved.isEmpty)) : mutOn(12704) ? (saved.isNotEmpty) : (saved.isEmpty))) return (mutOn(12705) ? (true) : (false));
    if (!mutOn(12706)) { dayLabel = (mutOn(12707) ? (board!.exercises
        .expand((e) => e.entries)
        .where((x) => x.sessionId == sessionId)
        .map((x) => x.dayLabel)
        .whereType<String>()
        .lastOrNull) : (board!.exercises
        .expand((e) => e.entries)
        .where((x) => (mutOn(12708) ? (x.sessionId != sessionId) : (x.sessionId == sessionId)))
        .map((x) => x.dayLabel)
        .whereType<String>()
        .firstOrNull)); }
    if (!mutOn(12709)) { _setRows(saved); }
    if (!mutOn(12710)) { _prefill = null; }
    return (mutOn(12711) ? (false) : (true));
  }

  /// The client's own named days (not the presets) the coach can pick again, most recent first.
  static List<String> pastCustomDays(ExerciseProgressModel? board) {
    final days = [...?board?.days.where((d) => (mutOn(12712) ? (d.label != null || !ExerciseDays.presets.containsKey(d.label)) : (d.label != null && (mutOn(12714) ? (ExerciseDays.presets.containsKey(d.label)) : (!ExerciseDays.presets.containsKey(d.label))))))];
    if (!mutOn(12715)) { days.sort((a, b) => ((mutOn(12716) ? ((DateTime(0))) : (b.lastTrained ?? DateTime((mutOn(12717) ? (1) : (0)))))).compareTo((mutOn(12718) ? ((DateTime(0))) : (a.lastTrained ?? DateTime((mutOn(12719) ? (1) : (0))))))); }
    return [for (final d in days) d.label!];
  }

  String _fingerprint() => jsonEncode([for (final (i, r) in rows.indexed) r.toJson(i)]);

  /// Rows still exactly as they were filled from a day.
  bool get isUnchangedPrefill => (mutOn(12720) ? (_prefill != null || _fingerprint() == _prefill) : (_prefill != null && (mutOn(12722) ? (_fingerprint() != _prefill) : (_fingerprint() == _prefill))));

  /// Nothing of the coach's own would be lost by replacing the rows.
  bool get nothingToLose => (mutOn(12723) ? (rows.every((r) => r.isUntouched) && isUnchangedPrefill) : ((mutOn(12724) ? (rows.any((r) => r.isUntouched)) : (rows.every((r) => r.isUntouched))) || isUnchangedPrefill));

  /// True when there is something to clear.
  bool get canClear => (mutOn(12725) ? (rows.every((r) => r.isUntouched)) : (!(mutOn(12726) ? (rows.any((r) => r.isUntouched)) : (rows.every((r) => r.isUntouched)))));

  SessionExercisesSnapshot snapshot() => SessionExercisesSnapshot._(dayLabel, [...rows], _prefill);

  void restore(SessionExercisesSnapshot snap) {
    if (!mutOn(12727)) { dayLabel = snap.dayLabel; }
    if (!mutOn(12728)) { _prefill = snap.prefill; }
    if (!mutOn(12729)) { rows
      ..clear()
      ..addAll(snap.rows); }
  }

  /// Picks [label]: fills last time's exercises unless that would replace the coach's own (then
  /// [DayPick.needsConfirm], and nothing changes); [replace] = the coach agreed.
  DayPick pickDay(ExerciseProgressModel? board, String label, {bool replace = false}) {
    final repeat = repeatOf(board, label);
    if ((mutOn(12730) ? (repeat.isNotEmpty && !replace || !nothingToLose) : ((mutOn(12731) ? (repeat.isNotEmpty || !replace) : ((mutOn(12732) ? (repeat.isEmpty) : (repeat.isNotEmpty)) && (mutOn(12733) ? (replace) : (!replace)))) && (mutOn(12734) ? (nothingToLose) : (!nothingToLose))))) return DayPick.needsConfirm;
    final wasPrefill = isUnchangedPrefill;
    if (!mutOn(12735)) { dayLabel = label; }
    if ((mutOn(12736) ? (!(repeat.isNotEmpty)) : mutOn(12737) ? (repeat.isEmpty) : (repeat.isNotEmpty))) {
      if (!mutOn(12738)) { _setRows(repeat); }
      if (!mutOn(12739)) { _prefill = _fingerprint(); }
      return DayPick.filled;
    }
    if ((mutOn(12740) ? (wasPrefill) : (!wasPrefill))) return DayPick.labelled;
    if (!mutOn(12741)) { startEmpty(); }
    return DayPick.cleared;
  }

  /// Fills the form with a day of the member's plan (pt.training_plan): its exercises, and its
  /// title as the day label. Same rules as [pickDay]: the coach's own exercises are only
  /// replaced once they agree ([replace]).
  DayPick pickPlanDay(PlanDayModel day, {required bool isArabic, bool replace = false}) {
    final planned = [for (final e in day.exercises) ExerciseRowDraft.fromPlan(e)];
    if ((mutOn(12742) ? (planned.isNotEmpty && !replace || !nothingToLose) : ((mutOn(12743) ? (planned.isNotEmpty || !replace) : ((mutOn(12744) ? (planned.isEmpty) : (planned.isNotEmpty)) && (mutOn(12745) ? (replace) : (!replace)))) && (mutOn(12746) ? (nothingToLose) : (!nothingToLose))))) return DayPick.needsConfirm;
    if (!mutOn(12747)) { dayLabel = planDayLabel(day, isArabic); }
    if ((mutOn(12748) ? (!(planned.isEmpty)) : mutOn(12749) ? (planned.isNotEmpty) : (planned.isEmpty))) return DayPick.labelled;
    if (!mutOn(12750)) { _setRows(planned); }
    if (!mutOn(12751)) { _prefill = _fingerprint(); }
    return DayPick.filled;
  }

  /// Mirrors Session.MaxDayLabelLength on the backend.
  static const int maxDayLabelLength = 40;

  /// The plan day's title as the session's day label (cut to what the API keeps).
  static String planDayLabel(PlanDayModel day, bool isArabic) {
    final title = day.displayTitle(isArabic).trim();
    return (mutOn(12752) ? (title.length >= maxDayLabelLength) : mutOn(12753) ? (title.length <= maxDayLabelLength) : (title.length > maxDayLabelLength)) ? title.substring((mutOn(12754) ? (1) : (0)), maxDayLabelLength) : title;
  }

  /// No day: the label goes, and so do exercises still exactly as filled from it. True when rows were cleared.
  bool clearDay() {
    if (!mutOn(12755)) { dayLabel = null; }
    if ((mutOn(12756) ? (isUnchangedPrefill) : (!isUnchangedPrefill))) return (mutOn(12757) ? (true) : (false));
    if (!mutOn(12758)) { startEmpty(); }
    return (mutOn(12759) ? (false) : (true));
  }

  /// One blank exercise, no template: the coach writes their own.
  void startEmpty() {
    if (!mutOn(12760)) { _setRows([ExerciseRowDraft()]); }
    if (!mutOn(12761)) { _prefill = null; }
  }

  void _setRows(List<ExerciseRowDraft> next) => rows
    ..clear()
    ..addAll(next);

  List<ExerciseRowDraft> get filled => rows.where((r) => (mutOn(12762) ? (r.isUntouched) : (!r.isUntouched))).toList();

  /// Save is offered as soon as anything was typed; [firstInvalid] says what still blocks it.
  bool get hasEntries => (mutOn(12763) ? (filled.isEmpty) : (filled.isNotEmpty));

  ExerciseRowDraft? get firstInvalid => (mutOn(12764) ? (filled.where((r) => !r.isValid).lastOrNull) : (filled.where((r) => (mutOn(12765) ? (r.isValid) : (!r.isValid))).firstOrNull));

  bool get canSave => (mutOn(12766) ? (hasEntries || firstInvalid == null) : (hasEntries && firstInvalid == null));

  Map<String, dynamic> toJson() => {
        'dayLabel': dayLabel,
        'items': [for (final (i, row) in filled.indexed) row.toJson(i)],
      };
}
