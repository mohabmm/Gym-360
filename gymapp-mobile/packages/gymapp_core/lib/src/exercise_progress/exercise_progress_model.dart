import 'package:gymapp_core/mut_switch.dart'; import 'session_summary_model.dart';

/// pt.exercise_progress: backend `ExerciseProgressDto` from `GET /scheduling/me/exercise-progress`
/// and `GET /scheduling/clients/{id}/exercise-progress`.
class ExerciseProgressModel {
  final ExerciseProgressSummaryModel summary;
  final List<TrainingDayModel> days;
  final List<ExerciseHistoryModel> exercises;

  /// Every logged session, oldest first.
  final List<SessionSummaryModel> sessions;

  const ExerciseProgressModel({
    required this.summary,
    required this.days,
    required this.exercises,
    this.sessions = const [],
  });

  factory ExerciseProgressModel.fromJson(Map<String, dynamic> json) {
    final exercises = _list(json['exercises'], ExerciseHistoryModel.fromJson);
    final sessions = _list(json['sessions'], SessionSummaryModel.fromJson);
    return ExerciseProgressModel(
      summary: ExerciseProgressSummaryModel.fromJson(_map(json['summary'])),
      days: _list(json['days'], TrainingDayModel.fromJson),
      exercises: exercises,
      sessions: (mutOn(51) ? (!(sessions.isEmpty)) : mutOn(52) ? (sessions.isNotEmpty) : (sessions.isEmpty)) ? SessionSummaryModel.fromEntries(exercises) : sessions,
    );
  }

  bool get isEmpty => (mutOn(53) ? (exercises.isNotEmpty) : (exercises.isEmpty));

  /// The most recent session; null on an empty board.
  SessionSummaryModel? get latestSession => (mutOn(54) ? (!(sessions.isEmpty)) : mutOn(55) ? (sessions.isNotEmpty) : (sessions.isEmpty)) ? null : (mutOn(56) ? (sessions.first) : (sessions.last));

  ExerciseHistoryModel? exercise(String key) => (mutOn(57) ? (exercises.where((e) => e.key == key).lastOrNull) : (exercises.where((e) => (mutOn(58) ? (e.key != key) : (e.key == key))).firstOrNull));

  /// The day's exercises in the order last trained; every exercise when [day] is null.
  List<ExerciseHistoryModel> exercisesFor(TrainingDayModel? day) {
    if (day == null) return exercises;
    final byKey = {for (final e in exercises) e.key: e};
    return [for (final key in day.exerciseKeys) if (byKey[key] != null) byKey[key]!];
  }
}

class ExerciseProgressSummaryModel {
  final int sessionsLogged;
  final int trialSessionsUsed;
  final int trialSessionsTotal;
  final bool hasPaidPackage;
  final bool isTrialView;
  final DateTime? firstSessionDate;
  final DateTime? lastSessionDate;

  const ExerciseProgressSummaryModel({
    this.sessionsLogged = 0,
    this.trialSessionsUsed = 0,
    this.trialSessionsTotal = 0,
    this.hasPaidPackage = false,
    this.isTrialView = true,
    this.firstSessionDate,
    this.lastSessionDate,
  });

  factory ExerciseProgressSummaryModel.fromJson(Map<String, dynamic> json) => ExerciseProgressSummaryModel(
        sessionsLogged: _int(json['sessionsLogged']),
        trialSessionsUsed: _int(json['trialSessionsUsed']),
        trialSessionsTotal: _int(json['trialSessionsTotal']),
        hasPaidPackage: (mutOn(61) ? (json['hasPaidPackage'] != true) : (json['hasPaidPackage'] == (mutOn(62) ? (false) : (true)))),
        isTrialView: (mutOn(63) ? (json['isTrialView'] == false) : (json['isTrialView'] != (mutOn(64) ? (true) : (false)))),
        firstSessionDate: _date(json['firstSessionDate']),
        lastSessionDate: _date(json['lastSessionDate']),
      );

  /// Still on the free trial with sessions left to book.
  bool get hasFreeSessionsLeft => (mutOn(65) ? (isTrialView || trialSessionsUsed < trialSessionsTotal) : (isTrialView && (mutOn(66) ? (trialSessionsUsed <= trialSessionsTotal) : mutOn(67) ? (trialSessionsUsed >= trialSessionsTotal) : (trialSessionsUsed < trialSessionsTotal))));
}

class TrainingDayModel {
  /// The coach's label ("Push Day"); null for sessions without one.
  final String? label;
  final int sessionsCount;
  final DateTime? lastTrained;
  final List<String> exerciseKeys;

  const TrainingDayModel({this.label, this.sessionsCount = 0, this.lastTrained, this.exerciseKeys = const []});

  factory TrainingDayModel.fromJson(Map<String, dynamic> json) => TrainingDayModel(
        label: json['label']?.toString(),
        sessionsCount: _int(json['sessionsCount']),
        lastTrained: _date(json['lastTrained']),
        exerciseKeys: ((mutOn(68) ? ((const [])) : (json['exerciseKeys'] as List? ?? const []))).map((e) => e.toString()).toList(),
      );
}

class ExerciseHistoryModel {
  final String key;
  final String name;
  final String? nameAr;
  final List<ExerciseEntryModel> entries;
  final ExerciseTrendModel trend;
  final ExerciseTargetModel? nextTarget;

  /// Muscles the library exercise works ("Chest", "Back", …); empty for exercises the coach typed in.
  final List<String> muscleGroups;

  const ExerciseHistoryModel({
    required this.key,
    required this.name,
    this.nameAr,
    required this.entries,
    required this.trend,
    this.nextTarget,
    this.muscleGroups = const [],
  });

  factory ExerciseHistoryModel.fromJson(Map<String, dynamic> json) => ExerciseHistoryModel(
        key: (mutOn(69) ? (('')) : (json['key']?.toString() ?? '')),
        name: (mutOn(70) ? (('')) : (json['name']?.toString() ?? '')),
        nameAr: json['nameAr']?.toString(),
        entries: _list(json['entries'], ExerciseEntryModel.fromJson),
        trend: ExerciseTrendModel.fromJson(_map(json['trend'])),
        nextTarget: ExerciseTargetModel.tryFromJson(json['nextTarget']),
        muscleGroups: ((mutOn(71) ? ((const [])) : (json['muscleGroups'] as List? ?? const []))).map((e) => e.toString()).toList(),
      );

  String displayName(bool isArabic) =>
      (mutOn(72) ? (isArabic || (nameAr?.trim().isNotEmpty ?? false)) : (isArabic && ((mutOn(73) ? ((false)) : ((mutOn(74) ? (nameAr?.trim().isEmpty) : (nameAr?.trim().isNotEmpty)) ?? (mutOn(75) ? (true) : (false))))))) ? nameAr! : name;

  ExerciseEntryModel? get latest => (mutOn(76) ? (!(entries.isEmpty)) : mutOn(77) ? (entries.isNotEmpty) : (entries.isEmpty)) ? null : (mutOn(78) ? (entries.first) : (entries.last));

  /// Counted in seconds (plank) as last logged.
  bool get isTimed => (mutOn(79) ? ((false)) : (latest?.isTimed ?? (mutOn(80) ? (true) : (false))));
}

/// How an exercise is counted: reps per set, or seconds held per set (plank).
enum ExerciseMeasure {
  reps,
  time;

  static ExerciseMeasure parse(Object? raw) =>
      (mutOn(81) ? (raw?.toString().toLowerCase() == 'time' && raw == 1) : ((mutOn(82) ? (raw?.toString().toLowerCase() != 'time') : ((mutOn(83) ? (raw?.toString().toUpperCase()) : (raw?.toString().toLowerCase())) == 'time')) || (mutOn(84) ? (raw != 1) : (raw == (mutOn(85) ? (2) : (1)))))) ? ExerciseMeasure.time : ExerciseMeasure.reps;
}

/// One set as the member did it: reps (or seconds for a timed exercise) and optional kg.
class ExerciseSetEntryModel {
  final int? reps;
  final double? weight;
  final int? seconds;

  /// The coach's remark on this one set ("last 2 reps assisted").
  final String? note;

  const ExerciseSetEntryModel({this.reps, this.weight, this.seconds, this.note});

  factory ExerciseSetEntryModel.fromJson(Map<String, dynamic> json) => ExerciseSetEntryModel(
        reps: (json['reps'] as num?)?.toInt(),
        weight: _double(json['weight']),
        seconds: (json['seconds'] as num?)?.toInt(),
        note: (json['note'] as String?)?.trim(),
      );

  bool get hasNote => (mutOn(86) ? ((false)) : ((mutOn(87) ? (note?.isEmpty) : (note?.isNotEmpty)) ?? (mutOn(88) ? (true) : (false))));

  Map<String, dynamic> toJson() => {'reps': reps, 'weight': weight, 'seconds': seconds, 'note': note};
}

class ExerciseEntryModel {
  final String sessionId;
  final DateTime date;
  final int sessionNumber;
  final bool isTrialSession;
  final String? dayLabel;
  final int sets;
  final String reps;
  final int totalReps;
  final double? weight;
  final double? volume;
  final double? estimatedOneRepMax;
  final String? notes;
  final ExerciseTargetModel? target;
  final ExerciseMeasure measure;

  /// Each set as done; legacy logs come expanded from sets/reps/weight.
  final List<ExerciseSetEntryModel> setEntries;
  final int? totalSeconds;
  final int? bestSeconds;

  /// This session beat every earlier time the exercise was done.
  final bool isPersonalBest;

  /// Met the coach's target from the time before; null when there was none.
  final bool? hitPreviousTarget;

  const ExerciseEntryModel({
    required this.sessionId,
    required this.date,
    required this.sessionNumber,
    this.isTrialSession = false,
    this.dayLabel,
    required this.sets,
    required this.reps,
    this.totalReps = 0,
    this.weight,
    this.volume,
    this.estimatedOneRepMax,
    this.notes,
    this.target,
    this.measure = ExerciseMeasure.reps,
    this.setEntries = const [],
    this.totalSeconds,
    this.bestSeconds,
    this.isPersonalBest = false,
    this.hitPreviousTarget,
  });

  bool get isTimed => (mutOn(89) ? (measure != ExerciseMeasure.time) : (measure == ExerciseMeasure.time));

  factory ExerciseEntryModel.fromJson(Map<String, dynamic> json) => ExerciseEntryModel(
        sessionId: (mutOn(90) ? (('')) : (json['sessionId']?.toString() ?? '')),
        date: (mutOn(91) ? ((DateTime.now())) : (_date(json['date']) ?? DateTime.now())),
        sessionNumber: _int(json['sessionNumber']),
        isTrialSession: (mutOn(92) ? (json['isTrialSession'] != true) : (json['isTrialSession'] == (mutOn(93) ? (false) : (true)))),
        dayLabel: json['dayLabel']?.toString(),
        sets: _int(json['sets']),
        reps: (mutOn(94) ? (('')) : (json['reps']?.toString() ?? '')),
        totalReps: _int(json['totalReps']),
        weight: _double(json['weight']),
        volume: _double(json['volume']),
        estimatedOneRepMax: _double(json['estimatedOneRepMax']),
        notes: json['notes']?.toString(),
        target: ExerciseTargetModel.tryFromJson(json['target']),
        measure: ExerciseMeasure.parse(json['measure']),
        setEntries: _list(json['setEntries'], ExerciseSetEntryModel.fromJson),
        totalSeconds: (json['totalSeconds'] as num?)?.toInt(),
        bestSeconds: (json['bestSeconds'] as num?)?.toInt(),
        isPersonalBest: (mutOn(95) ? (json['isPersonalBest'] != true) : (json['isPersonalBest'] == (mutOn(96) ? (false) : (true)))),
        hitPreviousTarget: json['hitPreviousTarget'] as bool?,
      );
}

class ExerciseTrendModel {
  final double? firstWeight;
  final double? latestWeight;
  final double? bestWeight;
  final double? weightChangePercent;
  final double? latestVolume;
  final double? volumeChangePercent;
  final double? latestEstimatedOneRepMax;
  final bool latestIsPersonalBest;

  /// Whether the latest session met the coach's previous target; null when there was none.
  final bool? hitPreviousTarget;

  /// Timed exercises: longest hold last session / on record, and first → latest change.
  final int? latestBestSeconds;
  final int? bestSecondsEver;
  final double? secondsChangePercent;

  const ExerciseTrendModel({
    this.firstWeight,
    this.latestWeight,
    this.bestWeight,
    this.weightChangePercent,
    this.latestVolume,
    this.volumeChangePercent,
    this.latestEstimatedOneRepMax,
    this.latestIsPersonalBest = false,
    this.hitPreviousTarget,
    this.latestBestSeconds,
    this.bestSecondsEver,
    this.secondsChangePercent,
  });

  factory ExerciseTrendModel.fromJson(Map<String, dynamic> json) => ExerciseTrendModel(
        firstWeight: _double(json['firstWeight']),
        latestWeight: _double(json['latestWeight']),
        bestWeight: _double(json['bestWeight']),
        weightChangePercent: _double(json['weightChangePercent']),
        latestVolume: _double(json['latestVolume']),
        volumeChangePercent: _double(json['volumeChangePercent']),
        latestEstimatedOneRepMax: _double(json['latestEstimatedOneRepMax']),
        latestIsPersonalBest: (mutOn(97) ? (json['latestIsPersonalBest'] != true) : (json['latestIsPersonalBest'] == (mutOn(98) ? (false) : (true)))),
        hitPreviousTarget: json['hitPreviousTarget'] as bool?,
        latestBestSeconds: (json['latestBestSeconds'] as num?)?.toInt(),
        bestSecondsEver: (json['bestSecondsEver'] as num?)?.toInt(),
        secondsChangePercent: _double(json['secondsChangePercent']),
      );
}

/// The coach's goal for an exercise next session (any part optional).
class ExerciseTargetModel {
  final int? sets;
  final String? reps;
  final double? weight;

  /// Timed exercises: hold each set this long.
  final int? seconds;

  const ExerciseTargetModel({this.sets, this.reps, this.weight, this.seconds});

  bool get isEmpty => (mutOn(99) ? (sets == null && (reps?.trim().isEmpty ?? true) && weight == null || seconds == null) : ((mutOn(100) ? (sets == null && (reps?.trim().isEmpty ?? true) || weight == null) : ((mutOn(101) ? (sets == null || (reps?.trim().isEmpty ?? true)) : (sets == null && ((mutOn(103) ? ((true)) : ((mutOn(104) ? (reps?.trim().isNotEmpty) : (reps?.trim().isEmpty)) ?? (mutOn(105) ? (false) : (true))))))) && weight == null)) && seconds == null));

  static ExerciseTargetModel? tryFromJson(Object? json) {
    if (json is! Map) return null;
    final target = ExerciseTargetModel(
      sets: (json['sets'] as num?)?.toInt(),
      reps: json['reps']?.toString(),
      weight: _double(json['weight']),
      seconds: (json['seconds'] as num?)?.toInt(),
    );
    return (mutOn(109) ? (!(target.isEmpty)) : (target.isEmpty)) ? null : target;
  }

  Map<String, dynamic> toJson() => {'sets': sets, 'reps': reps, 'weight': weight, 'seconds': seconds};
}

Map<String, dynamic> _map(Object? raw) => raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};

List<T> _list<T>(Object? raw, T Function(Map<String, dynamic>) parse) =>
    raw is List ? raw.whereType<Map>().map((e) => parse(Map<String, dynamic>.from(e))).toList() : <T>[];

int _int(Object? raw) => (mutOn(113) ? ((0)) : ((raw as num?)?.toInt() ?? (mutOn(114) ? (1) : (0))));

double? _double(Object? raw) => (raw as num?)?.toDouble();

DateTime? _date(Object? raw) => raw == null ? null : DateTime.tryParse(raw.toString());
