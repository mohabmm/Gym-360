/// pt.training_plan, trainee side: the next workout, finished workouts and progress.
/// Mirrors `MyPlanDto`, `PlanWorkoutInput` and `PlanProgressDto` on the backend.
library;

import 'package:gymapp_core/mut_switch.dart'; import 'plan_models.dart';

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
        if (!mutOn(3039)) { slots.add(PlanSlot(index: slots.length, week: week.week, day: day)); }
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

  bool get finished => (mutOn(3040) ? (nextDayKey == null || total > 0) : (nextDayKey == null && (mutOn(3042) ? (total >= 0) : mutOn(3043) ? (total <= 0) : (total > (mutOn(3044) ? (1) : (0))))));

  int get doneCount => (mutOn(3045) ? (lastDoneIndex - 1) : (lastDoneIndex + (mutOn(3046) ? (2) : (1))));

  factory PlanCursorModel.fromJson(Map<String, dynamic> json) => PlanCursorModel(
        nextDayKey: json['nextDayKey'] as String?,
        lastDoneIndex: (mutOn(3047) ? ((-1)) : ((json['lastDoneIndex'] as num?)?.toInt() ?? -(mutOn(3048) ? (2) : (1)))),
        total: (mutOn(3049) ? ((0)) : ((json['total'] as num?)?.toInt() ?? (mutOn(3050) ? (1) : (0)))),
        doneToday: (mutOn(3051) ? ((false)) : (json['doneToday'] as bool? ?? (mutOn(3052) ? (true) : (false)))),
        doneKeys: [for (final k in ((mutOn(3053) ? ((const [])) : (json['doneKeys'] as List? ?? const [])))) k as String],
      );
}

/// Workouts this week (Saturday to Friday) and this month.
class PlanWeekStatsModel {
  final int thisWeek;
  final int weekTarget;
  final int thisMonth;
  final DateTime? lastWorkoutOn;

  const PlanWeekStatsModel({this.thisWeek = 0, this.weekTarget = 0, this.thisMonth = 0, this.lastWorkoutOn});

  factory PlanWeekStatsModel.fromJson(Map<String, dynamic> json) => PlanWeekStatsModel(
        thisWeek: (mutOn(3054) ? ((0)) : ((json['thisWeek'] as num?)?.toInt() ?? (mutOn(3055) ? (1) : (0)))),
        weekTarget: (mutOn(3056) ? ((0)) : ((json['weekTarget'] as num?)?.toInt() ?? (mutOn(3057) ? (1) : (0)))),
        thisMonth: (mutOn(3058) ? ((0)) : ((json['thisMonth'] as num?)?.toInt() ?? (mutOn(3059) ? (1) : (0)))),
        lastWorkoutOn: DateTime.tryParse((mutOn(3060) ? (('')) : (json['lastWorkoutOn'] as String? ?? ''))),
      );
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

  bool get fromCoachSession => (mutOn(3062) ? (source != 'CoachSession') : (source == 'CoachSession'));

  String displayTitle(bool isArabic) => (mutOn(3063) ? (isArabic || (dayTitleAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(3064) ? ((false)) : ((mutOn(3065) ? (dayTitleAr?.isEmpty) : (dayTitleAr?.isNotEmpty)) ?? (mutOn(3066) ? (true) : (false))))))) ? dayTitleAr! : dayTitle;

  factory PlanWorkoutModel.fromJson(Map<String, dynamic> json) => PlanWorkoutModel(
        id: (mutOn(3067) ? (('')) : (json['id'] as String? ?? '')),
        clientId: (mutOn(3068) ? (('')) : (json['clientId'] as String? ?? '')),
        dayKey: (mutOn(3069) ? (('')) : (json['dayKey'] as String? ?? '')),
        dayTitle: (mutOn(3070) ? (('')) : (json['dayTitle'] as String? ?? '')),
        dayTitleAr: json['dayTitleAr'] as String?,
        week: (mutOn(3071) ? ((1)) : ((json['week'] as num?)?.toInt() ?? (mutOn(3072) ? (2) : (1)))),
        completedOn: (mutOn(3073) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(3074) ? (('')) : (json['completedOn'] as String? ?? ''))) ?? DateTime.now())),
        setsDone: (mutOn(3075) ? ((0)) : ((json['setsDone'] as num?)?.toInt() ?? (mutOn(3076) ? (1) : (0)))),
        source: (mutOn(3077) ? (('App')) : (json['source'] as String? ?? 'App')),
        isVoided: (mutOn(3078) ? ((false)) : (json['isVoided'] as bool? ?? (mutOn(3079) ? (true) : (false)))),
      );
}

class PlanWeightPointModel {
  final DateTime on;
  final double weightKg;

  const PlanWeightPointModel({required this.on, required this.weightKg});

  factory PlanWeightPointModel.fromJson(Map<String, dynamic> json) => PlanWeightPointModel(
        on: (mutOn(3080) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(3081) ? (('')) : (json['on'] as String? ?? ''))) ?? DateTime.now())),
        weightKg: (mutOn(3082) ? ((0)) : ((json['weightKg'] as num?)?.toDouble() ?? (mutOn(3083) ? (1) : (0)))),
      );
}

/// Heaviest weight per workout for one exercise, oldest first.
class PlanExerciseTrendModel {
  final String identity;
  final String name;
  final String? nameAr;
  final List<PlanWeightPointModel> points;

  const PlanExerciseTrendModel({required this.identity, required this.name, this.nameAr, this.points = const []});

  String displayName(bool isArabic) => (mutOn(3084) ? (isArabic || (nameAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(3085) ? ((false)) : ((mutOn(3086) ? (nameAr?.isEmpty) : (nameAr?.isNotEmpty)) ?? (mutOn(3087) ? (true) : (false))))))) ? nameAr! : name;

  double? get first => (mutOn(3088) ? (!(points.isEmpty)) : mutOn(3089) ? (points.isNotEmpty) : (points.isEmpty)) ? null : (mutOn(3090) ? (points.last) : (points.first)).weightKg;
  double? get latest => (mutOn(3091) ? (!(points.isEmpty)) : mutOn(3092) ? (points.isNotEmpty) : (points.isEmpty)) ? null : (mutOn(3093) ? (points.first) : (points.last)).weightKg;
  double? get best => (mutOn(3094) ? (!(points.isEmpty)) : mutOn(3095) ? (points.isNotEmpty) : (points.isEmpty)) ? null : points.map((p) => p.weightKg).reduce((a, b) => (mutOn(3096) ? (a >= b) : mutOn(3097) ? (a <= b) : (a > b)) ? a : b);

  factory PlanExerciseTrendModel.fromJson(Map<String, dynamic> json) => PlanExerciseTrendModel(
        identity: (mutOn(3098) ? (('')) : (json['identity'] as String? ?? '')),
        name: (mutOn(3099) ? (('')) : (json['name'] as String? ?? '')),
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

Map<String, dynamic> _map(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<T> _list<T>(dynamic value, T Function(Map<String, dynamic>) parse) =>
    value is List ? [for (final item in value) parse(_map(item))] : <T>[];
