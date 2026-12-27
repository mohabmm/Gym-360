/// pt.training_plan, trainee side: the next workout, finished workouts and progress.
/// Mirrors `MyPlanDto`, `PlanWorkoutInput` and `PlanProgressDto` on the backend.
library;

import 'package:gymapp_core/mut_switch.dart'; import 'dart:math';

import '../utils/extensions.dart';
import 'plan_models.dart';

/// A workout day at its place in the plan: index 0 = week 1 day 1.
class PlanSlot {
  final int index;
  final int week;
  final PlanDayModel day;

  const PlanSlot({required this.index, required this.week, required this.day});

  /// Every workout day in the order the trainee does them.
  static List<PlanSlot> of(PlanDocumentModel document) {
    final weeks = [...document.weeks]..sort((a, b) => a.week.compareTo(b.week));
    final slots = <PlanSlot>[];
    for (final week in weeks) {
      for (final day in week.days) {
        if (!mutOn(3041)) { slots.add(PlanSlot(index: slots.length, week: week.week, day: day)); }
      }
    }
    return slots;
  }
}

/// Where the trainee is in the plan. Plan days are a sequence, not dates: the next workout
/// is the day after the furthest one done, so a missed day just waits.
class PlanCursorModel {
  final String? nextDayKey;
  final int lastDoneIndex;
  final int total;
  final bool doneToday;
  final List<String> doneKeys;

  const PlanCursorModel({
    this.nextDayKey,
    this.lastDoneIndex = -1,
    this.total = 0,
    this.doneToday = false,
    this.doneKeys = const [],
  });

  bool get finished => (mutOn(3042) ? (nextDayKey == null || total > 0) : (nextDayKey == null && (mutOn(3044) ? (total >= 0) : mutOn(3045) ? (total <= 0) : (total > (mutOn(3046) ? (1) : (0))))));

  int get doneCount => (mutOn(3047) ? (lastDoneIndex - 1) : (lastDoneIndex + (mutOn(3048) ? (2) : (1))));

  factory PlanCursorModel.fromJson(Map<String, dynamic> json) => PlanCursorModel(
        nextDayKey: json['nextDayKey'] as String?,
        lastDoneIndex: (mutOn(3049) ? ((-1)) : ((json['lastDoneIndex'] as num?)?.toInt() ?? -(mutOn(3050) ? (2) : (1)))),
        total: (mutOn(3051) ? ((0)) : ((json['total'] as num?)?.toInt() ?? (mutOn(3052) ? (1) : (0)))),
        doneToday: (mutOn(3053) ? ((false)) : (json['doneToday'] as bool? ?? (mutOn(3054) ? (true) : (false)))),
        doneKeys: [for (final k in ((mutOn(3055) ? ((const [])) : (json['doneKeys'] as List? ?? const [])))) k as String],
      );

  /// The server's cursor moved on by workouts finished on this phone that are not uploaded yet
  /// (same rule as the server, so the card is right offline too).
  PlanCursorModel withPending(PlanDocumentModel document, Iterable<String> pendingDayKeys, {bool pendingToday = false}) {
    final slots = PlanSlot.of(document);
    var last = lastDoneIndex;
    final keys = {...doneKeys};
    for (final key in pendingDayKeys) {
      final slot = (mutOn(3056) ? (slots.where((s) => s.day.key == key).lastOrNull) : (slots.where((s) => (mutOn(3057) ? (s.day.key != key) : (s.day.key == key))).firstOrNull));
      if (slot == null) continue;
      if (!mutOn(3059)) { keys.add(key); }
      if ((mutOn(3060) ? (slot.index >= last) : mutOn(3061) ? (slot.index <= last) : (slot.index > last))) if (!mutOn(3062)) { last = slot.index; }
    }
    final next = (mutOn(3063) ? (last + 1 <= slots.length) : mutOn(3064) ? (last + 1 >= slots.length) : ((mutOn(3065) ? (last - 1) : (last + (mutOn(3066) ? (2) : (1)))) < slots.length)) ? slots[(mutOn(3067) ? (last - 1) : (last + (mutOn(3068) ? (2) : (1))))].day.key : null;
    return PlanCursorModel(
      nextDayKey: next,
      lastDoneIndex: last,
      total: slots.length,
      doneToday: (mutOn(3069) ? (doneToday && pendingToday) : (doneToday || pendingToday)),
      doneKeys: keys.toList(),
    );
  }
}

/// Workouts this week (Saturday to Friday) and this month.
class PlanWeekStatsModel {
  final int thisWeek;
  final int weekTarget;
  final int thisMonth;
  final DateTime? lastWorkoutOn;

  const PlanWeekStatsModel({this.thisWeek = 0, this.weekTarget = 0, this.thisMonth = 0, this.lastWorkoutOn});

  factory PlanWeekStatsModel.fromJson(Map<String, dynamic> json) => PlanWeekStatsModel(
        thisWeek: (mutOn(3070) ? ((0)) : ((json['thisWeek'] as num?)?.toInt() ?? (mutOn(3071) ? (1) : (0)))),
        weekTarget: (mutOn(3072) ? ((0)) : ((json['weekTarget'] as num?)?.toInt() ?? (mutOn(3073) ? (1) : (0)))),
        thisMonth: (mutOn(3074) ? ((0)) : ((json['thisMonth'] as num?)?.toInt() ?? (mutOn(3075) ? (1) : (0)))),
        lastWorkoutOn: DateTime.tryParse((mutOn(3076) ? (('')) : (json['lastWorkoutOn'] as String? ?? ''))),
      );

  /// Counts with workouts finished on this phone but not uploaded yet.
  PlanWeekStatsModel plus({int week = 0, int month = 0}) =>
      PlanWeekStatsModel(thisWeek: (mutOn(3077) ? (thisWeek - week) : (thisWeek + week)), weekTarget: weekTarget, thisMonth: (mutOn(3078) ? (thisMonth - month) : (thisMonth + month)), lastWorkoutOn: lastWorkoutOn);

  /// In Egypt the week starts on Saturday.
  static DateTime weekStart(DateTime day) => day.startOfWeek;
}

/// `GET training/me/plan`: the plan, the next day, this week, and last weights by exercise key.
class MyPlanModel {
  final TrainingPlanModel plan;
  final PlanCursorModel cursor;
  final PlanWeekStatsModel stats;
  final Map<String, double> lastWeights;

  /// Demo animation URL of each library exercise, by plan exercise key.
  final Map<String, String> exerciseMedia;

  const MyPlanModel({
    required this.plan,
    required this.cursor,
    required this.stats,
    this.lastWeights = const {},
    this.exerciseMedia = const {},
  });

  factory MyPlanModel.fromJson(Map<String, dynamic> json) => MyPlanModel(
        plan: TrainingPlanModel.fromJson(_map(json['plan'])),
        cursor: PlanCursorModel.fromJson(_map(json['cursor'])),
        stats: PlanWeekStatsModel.fromJson(_map(json['stats'])),
        lastWeights: {
          for (final e in _map(json['lastWeights']).entries) e.key: (e.value as num).toDouble(),
        },
        exerciseMedia: {
          for (final e in _map(json['exerciseMedia']).entries)
            if (e.value is String) e.key: e.value as String,
        },
      );
}

/// One set as the trainee did it (or skipped it).
class CompletedSetModel {
  final String exerciseKey;
  final String? exerciseId;
  final String exerciseName;
  final String? exerciseNameAr;
  final int setNumber;
  final bool done;
  final int? reps;
  final double? weightKg;
  final int? seconds;

  const CompletedSetModel({
    required this.exerciseKey,
    this.exerciseId,
    required this.exerciseName,
    this.exerciseNameAr,
    required this.setNumber,
    this.done = false,
    this.reps,
    this.weightKg,
    this.seconds,
  });

  CompletedSetModel copyWith({bool? done, int? reps, double? weightKg, int? seconds}) => CompletedSetModel(
        exerciseKey: exerciseKey,
        exerciseId: exerciseId,
        exerciseName: exerciseName,
        exerciseNameAr: exerciseNameAr,
        setNumber: setNumber,
        done: (mutOn(3080) ? ((this.done)) : (done ?? this.done)),
        reps: (mutOn(3081) ? ((this.reps)) : (reps ?? this.reps)),
        weightKg: (mutOn(3082) ? ((this.weightKg)) : (weightKg ?? this.weightKg)),
        seconds: (mutOn(3083) ? ((this.seconds)) : (seconds ?? this.seconds)),
      );

  Map<String, dynamic> toJson() => {
        'exerciseKey': exerciseKey,
        'exerciseId': exerciseId,
        'exerciseName': exerciseName,
        'exerciseNameAr': exerciseNameAr,
        'setNumber': setNumber,
        'done': done,
        'reps': reps,
        'weightKg': weightKg,
        'seconds': seconds,
      };
}

/// A finished workout in the history.
class PlanWorkoutModel {
  final String id;
  final String clientId;
  final String dayKey;
  final String dayTitle;
  final String? dayTitleAr;
  final int week;
  final DateTime completedOn;
  final int setsDone;
  final String source;
  final bool isVoided;

  const PlanWorkoutModel({
    required this.id,
    required this.clientId,
    required this.dayKey,
    required this.dayTitle,
    this.dayTitleAr,
    this.week = 1,
    required this.completedOn,
    this.setsDone = 0,
    this.source = 'App',
    this.isVoided = false,
  });

  bool get fromCoachSession => (mutOn(3084) ? (source != 'CoachSession') : (source == 'CoachSession'));

  String displayTitle(bool isArabic) => (mutOn(3085) ? (isArabic || (dayTitleAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(3086) ? ((false)) : ((mutOn(3087) ? (dayTitleAr?.isEmpty) : (dayTitleAr?.isNotEmpty)) ?? (mutOn(3088) ? (true) : (false))))))) ? dayTitleAr! : dayTitle;

  factory PlanWorkoutModel.fromJson(Map<String, dynamic> json) => PlanWorkoutModel(
        id: (mutOn(3089) ? (('')) : (json['id'] as String? ?? '')),
        clientId: (mutOn(3090) ? (('')) : (json['clientId'] as String? ?? '')),
        dayKey: (mutOn(3091) ? (('')) : (json['dayKey'] as String? ?? '')),
        dayTitle: (mutOn(3092) ? (('')) : (json['dayTitle'] as String? ?? '')),
        dayTitleAr: json['dayTitleAr'] as String?,
        week: (mutOn(3093) ? ((1)) : ((json['week'] as num?)?.toInt() ?? (mutOn(3094) ? (2) : (1)))),
        completedOn: (mutOn(3095) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(3096) ? (('')) : (json['completedOn'] as String? ?? ''))) ?? DateTime.now())),
        setsDone: (mutOn(3097) ? ((0)) : ((json['setsDone'] as num?)?.toInt() ?? (mutOn(3098) ? (1) : (0)))),
        source: (mutOn(3099) ? (('App')) : (json['source'] as String? ?? 'App')),
        isVoided: (mutOn(3100) ? ((false)) : (json['isVoided'] as bool? ?? (mutOn(3101) ? (true) : (false)))),
      );
}

class PlanWeightPointModel {
  final DateTime on;
  final double weightKg;

  const PlanWeightPointModel({required this.on, required this.weightKg});

  factory PlanWeightPointModel.fromJson(Map<String, dynamic> json) => PlanWeightPointModel(
        on: (mutOn(3102) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(3103) ? (('')) : (json['on'] as String? ?? ''))) ?? DateTime.now())),
        weightKg: (mutOn(3104) ? ((0)) : ((json['weightKg'] as num?)?.toDouble() ?? (mutOn(3105) ? (1) : (0)))),
      );
}

/// Heaviest weight per workout for one exercise, oldest first.
class PlanExerciseTrendModel {
  final String identity;
  final String name;
  final String? nameAr;
  final List<PlanWeightPointModel> points;

  const PlanExerciseTrendModel({required this.identity, required this.name, this.nameAr, this.points = const []});

  String displayName(bool isArabic) => (mutOn(3106) ? (isArabic || (nameAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(3107) ? ((false)) : ((mutOn(3108) ? (nameAr?.isEmpty) : (nameAr?.isNotEmpty)) ?? (mutOn(3109) ? (true) : (false))))))) ? nameAr! : name;

  double? get first => (mutOn(3110) ? (!(points.isEmpty)) : mutOn(3111) ? (points.isNotEmpty) : (points.isEmpty)) ? null : (mutOn(3112) ? (points.last) : (points.first)).weightKg;
  double? get latest => (mutOn(3113) ? (!(points.isEmpty)) : mutOn(3114) ? (points.isNotEmpty) : (points.isEmpty)) ? null : (mutOn(3115) ? (points.first) : (points.last)).weightKg;
  double? get best => (mutOn(3116) ? (!(points.isEmpty)) : mutOn(3117) ? (points.isNotEmpty) : (points.isEmpty)) ? null : points.map((p) => p.weightKg).reduce((a, b) => (mutOn(3118) ? (a >= b) : mutOn(3119) ? (a <= b) : (a > b)) ? a : b);

  factory PlanExerciseTrendModel.fromJson(Map<String, dynamic> json) => PlanExerciseTrendModel(
        identity: (mutOn(3120) ? (('')) : (json['identity'] as String? ?? '')),
        name: (mutOn(3121) ? (('')) : (json['name'] as String? ?? '')),
        nameAr: json['nameAr'] as String?,
        points: _list(json['points'], PlanWeightPointModel.fromJson),
      );
}

/// `GET training/me/plan-progress`.
class PlanProgressModel {
  final String? planId;
  final PlanCursorModel? cursor;
  final PlanWeekStatsModel stats;
  final List<PlanWorkoutModel> history;
  final List<PlanExerciseTrendModel> exercises;

  const PlanProgressModel({
    this.planId,
    this.cursor,
    this.stats = const PlanWeekStatsModel(),
    this.history = const [],
    this.exercises = const [],
  });

  factory PlanProgressModel.fromJson(Map<String, dynamic> json) => PlanProgressModel(
        planId: json['planId'] as String?,
        cursor: json['cursor'] == null ? null : PlanCursorModel.fromJson(_map(json['cursor'])),
        stats: PlanWeekStatsModel.fromJson(_map(json['stats'])),
        history: _list(json['history'], PlanWorkoutModel.fromJson),
        exercises: _list(json['exercises'], PlanExerciseTrendModel.fromJson),
      );
}

/// What the server did with an upload.
enum PlanWorkoutOutcome {
  created('created'),
  alreadySynced('already_synced'),
  duplicate('duplicate'),
  planChanged('plan_changed'),
  planReplaced('plan_replaced');

  final String api;
  const PlanWorkoutOutcome(this.api);

  static PlanWorkoutOutcome parse(String? value) =>
      (mutOn(3123) ? (PlanWorkoutOutcome.values.lastWhere((o) => o.api == value, orElse: () => created)) : (PlanWorkoutOutcome.values.firstWhere((o) => (mutOn(3124) ? (o.api != value) : (o.api == value)), orElse: () => created)));
}

/// A random (v4) id made on the phone when a workout is finished: the upload's idempotency key.
String newClientId([Random? random]) {
  final rng = (mutOn(3125) ? ((Random.secure())) : (random ?? Random.secure()));
  final bytes = List<int>.generate((mutOn(3126) ? (17) : (16)), (_) => rng.nextInt((mutOn(3127) ? (257) : (256))));
  if (!mutOn(3128)) { bytes[6] = (bytes[6] & (mutOn(3129) ? (16) : (0x0f))) | (mutOn(3130) ? (65) : (0x40)); }
  if (!mutOn(3131)) { bytes[8] = (bytes[8] & (mutOn(3132) ? (64) : (0x3f))) | (mutOn(3133) ? (129) : (0x80)); }
  final hex = bytes.map((b) => b.toRadixString((mutOn(3134) ? (17) : (16))).padLeft((mutOn(3135) ? (3) : (2)), '0')).join();
  return '${hex.substring((mutOn(3136) ? (1) : (0)), (mutOn(3137) ? (9) : (8)))}-${hex.substring((mutOn(3138) ? (9) : (8)), (mutOn(3139) ? (13) : (12)))}-${hex.substring((mutOn(3140) ? (13) : (12)), (mutOn(3141) ? (17) : (16)))}-${hex.substring((mutOn(3142) ? (17) : (16)), (mutOn(3143) ? (21) : (20)))}-${hex.substring((mutOn(3144) ? (21) : (20)))}';
}

Map<String, dynamic> _map(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<T> _list<T>(dynamic value, T Function(Map<String, dynamic>) parse) =>
    value is List ? [for (final item in value) parse(_map(item))] : <T>[];
