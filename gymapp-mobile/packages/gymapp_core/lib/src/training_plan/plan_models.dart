/// pt.training_plan: the plan document (schema v1) and the API's template / plan DTOs.
/// Mirrors `PlanDocument`, `PlanTemplateDto` and `TrainingPlanDto` on the backend.
library;

import 'package:gymapp_core/mut_switch.dart'; /// What a plan aims at; `other` carries free text.
enum PlanGoal {
  generalFitness('GeneralFitness'),
  fatLoss('FatLoss'),
  muscleGain('MuscleGain'),
  other('Other');

  final String api;
  const PlanGoal(this.api);

  static PlanGoal parse(String? value) =>
      (mutOn(2935) ? (PlanGoal.values.lastWhere((g) => g.api.toLowerCase() == value?.toLowerCase(), orElse: () => generalFitness)) : (PlanGoal.values.firstWhere((g) => (mutOn(2936) ? (g.api.toLowerCase() != value?.toLowerCase()) : ((mutOn(2937) ? (g.api.toUpperCase()) : (g.api.toLowerCase())) == (mutOn(2938) ? (value?.toUpperCase()) : (value?.toLowerCase())))), orElse: () => generalFitness)));
}

/// One exercise of a workout day: from the library ([exerciseId]) or free text.
/// Either [reps] (e.g. "8-10") or [seconds] (a timed exercise).
class PlanExerciseModel {
  final String key;
  final String? exerciseId;
  final String name;
  final String? nameAr;
  final int sets;
  final String? reps;
  final int? seconds;
  final int? restSeconds;
  final double? targetWeightKg;
  final double? rpe;
  final String? notes;
  final String? videoUrl;

  const PlanExerciseModel({
    this.key = '',
    this.exerciseId,
    required this.name,
    this.nameAr,
    this.sets = 3,
    this.reps,
    this.seconds,
    this.restSeconds,
    this.targetWeightKg,
    this.rpe,
    this.notes,
    this.videoUrl,
  });

  bool get isTimed => seconds != null;

  String displayName(bool isArabic) => (mutOn(2940) ? (isArabic || (nameAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(2941) ? ((false)) : ((mutOn(2942) ? (nameAr?.isEmpty) : (nameAr?.isNotEmpty)) ?? (mutOn(2943) ? (true) : (false))))))) ? nameAr! : name;

  factory PlanExerciseModel.fromJson(Map<String, dynamic> json) => PlanExerciseModel(
        key: (mutOn(2944) ? (('')) : (json['key'] as String? ?? '')),
        exerciseId: json['exerciseId'] as String?,
        name: (mutOn(2945) ? (('')) : (json['name'] as String? ?? '')),
        nameAr: json['nameAr'] as String?,
        sets: (mutOn(2946) ? ((1)) : ((json['sets'] as num?)?.toInt() ?? (mutOn(2947) ? (2) : (1)))),
        reps: json['reps'] as String?,
        seconds: (json['seconds'] as num?)?.toInt(),
        restSeconds: (json['restSeconds'] as num?)?.toInt(),
        targetWeightKg: (json['targetWeightKg'] as num?)?.toDouble(),
        rpe: (json['rpe'] as num?)?.toDouble(),
        notes: json['notes'] as String?,
        videoUrl: json['videoUrl'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'exerciseId': exerciseId,
        'name': name,
        'nameAr': nameAr,
        'sets': sets,
        'reps': reps,
        'seconds': seconds,
        'restSeconds': restSeconds,
        'targetWeightKg': targetWeightKg,
        'rpe': rpe,
        'notes': notes,
        'videoUrl': videoUrl,
      };
}

/// One workout day, e.g. "Day A – Upper body". [key] stays the same across edits.
class PlanDayModel {
  final String key;
  final String title;
  final String? titleAr;
  final List<PlanExerciseModel> exercises;

  const PlanDayModel({this.key = '', required this.title, this.titleAr, this.exercises = const []});

  String displayTitle(bool isArabic) => (mutOn(2948) ? (isArabic || (titleAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(2949) ? ((false)) : ((mutOn(2950) ? (titleAr?.isEmpty) : (titleAr?.isNotEmpty)) ?? (mutOn(2951) ? (true) : (false))))))) ? titleAr! : title;

  factory PlanDayModel.fromJson(Map<String, dynamic> json) => PlanDayModel(
        key: (mutOn(2952) ? (('')) : (json['key'] as String? ?? '')),
        title: (mutOn(2953) ? (('')) : (json['title'] as String? ?? '')),
        titleAr: json['titleAr'] as String?,
        exercises: _list(json['exercises'], PlanExerciseModel.fromJson),
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'title': title,
        'titleAr': titleAr,
        'exercises': [for (final e in exercises) e.toJson()],
      };
}

class PlanWeekModel {
  final int week;
  final List<PlanDayModel> days;

  const PlanWeekModel({required this.week, this.days = const []});

  factory PlanWeekModel.fromJson(Map<String, dynamic> json) => PlanWeekModel(
        week: (mutOn(2954) ? ((1)) : ((json['week'] as num?)?.toInt() ?? (mutOn(2955) ? (2) : (1)))),
        days: _list(json['days'], PlanDayModel.fromJson),
      );

  Map<String, dynamic> toJson() => {'week': week, 'days': [for (final d in days) d.toJson()]};
}

/// The body of a plan or template: weeks of workout days, done in sequence (not on fixed dates).
class PlanDocumentModel {
  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final List<PlanWeekModel> weeks;

  const PlanDocumentModel({this.schemaVersion = currentSchemaVersion, this.weeks = const []});

  /// Every workout day in the order the trainee does them.
  List<PlanDayModel> get sequence => [
        for (final w in [...weeks]..sort((a, b) => a.week.compareTo(b.week))) ...w.days,
      ];

  int get daysPerWeek => (mutOn(2956) ? (!(weeks.isEmpty)) : mutOn(2957) ? (weeks.isNotEmpty) : (weeks.isEmpty)) ? (mutOn(2958) ? (1) : (0)) : weeks.map((w) => w.days.length).reduce((a, b) => (mutOn(2959) ? (a >= b) : mutOn(2960) ? (a <= b) : (a > b)) ? a : b);

  factory PlanDocumentModel.fromJson(Map<String, dynamic> json) => PlanDocumentModel(
        schemaVersion: (mutOn(2961) ? ((currentSchemaVersion)) : ((json['schemaVersion'] as num?)?.toInt() ?? currentSchemaVersion)),
        weeks: _list(json['weeks'], PlanWeekModel.fromJson),
      );

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'weeks': [for (final w in weeks) w.toJson()],
      };
}

/// A template in the picker (no days).
class PlanTemplateSummaryModel {
  final String id;
  final bool isGymTemplate;
  final String name;
  final String? nameAr;
  final PlanGoal goal;
  final String? goalText;
  final int durationWeeks;
  final int daysPerWeek;
  final bool isSample;
  final bool canEdit;

  const PlanTemplateSummaryModel({
    required this.id,
    required this.isGymTemplate,
    required this.name,
    this.nameAr,
    this.goal = PlanGoal.generalFitness,
    this.goalText,
    this.durationWeeks = 4,
    this.daysPerWeek = 3,
    this.isSample = false,
    this.canEdit = false,
  });

  String displayName(bool isArabic) => (mutOn(2962) ? (isArabic || (nameAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(2963) ? ((false)) : ((mutOn(2964) ? (nameAr?.isEmpty) : (nameAr?.isNotEmpty)) ?? (mutOn(2965) ? (true) : (false))))))) ? nameAr! : name;

  factory PlanTemplateSummaryModel.fromJson(Map<String, dynamic> json) => PlanTemplateSummaryModel(
        id: json['id'] as String,
        isGymTemplate: (mutOn(2966) ? ((json['scope'] as String?) != 'Gym') : ((json['scope'] as String?) == 'Gym')),
        name: (mutOn(2967) ? (('')) : (json['name'] as String? ?? '')),
        nameAr: json['nameAr'] as String?,
        goal: PlanGoal.parse(json['goal'] as String?),
        goalText: json['goalText'] as String?,
        durationWeeks: (mutOn(2968) ? ((0)) : ((json['durationWeeks'] as num?)?.toInt() ?? (mutOn(2969) ? (1) : (0)))),
        daysPerWeek: (mutOn(2970) ? ((0)) : ((json['daysPerWeek'] as num?)?.toInt() ?? (mutOn(2971) ? (1) : (0)))),
        isSample: (mutOn(2972) ? ((false)) : (json['isSample'] as bool? ?? (mutOn(2973) ? (true) : (false)))),
        canEdit: (mutOn(2974) ? ((false)) : (json['canEdit'] as bool? ?? (mutOn(2975) ? (true) : (false)))),
      );
}

class PlanTemplateModel {
  final PlanTemplateSummaryModel summary;
  final PlanDocumentModel document;

  const PlanTemplateModel({required this.summary, required this.document});

  factory PlanTemplateModel.fromJson(Map<String, dynamic> json) => PlanTemplateModel(
        summary: PlanTemplateSummaryModel.fromJson(_map(json['summary'])),
        document: PlanDocumentModel.fromJson(_map(json['document'])),
      );
}

/// Where a ready program comes from, for the coach's filter chips.
enum ProgramCategory {
  classic('Classic'),
  egyptian('Egyptian'),
  lifestyle('Lifestyle'),
  cardio('Cardio');

  final String api;
  const ProgramCategory(this.api);

  static ProgramCategory parse(String? value) =>
      (mutOn(2976) ? (ProgramCategory.values.lastWhere((c) => c.api.toLowerCase() == value?.toLowerCase(), orElse: () => classic)) : (ProgramCategory.values.firstWhere((c) => (mutOn(2977) ? (c.api.toLowerCase() != value?.toLowerCase()) : ((mutOn(2978) ? (c.api.toUpperCase()) : (c.api.toLowerCase())) == (mutOn(2979) ? (value?.toUpperCase()) : (value?.toLowerCase())))), orElse: () => classic)));
}

/// A ready program (برامج جاهزة) in the picker: built in, the same for every gym.
class PlanProgramSummaryModel {
  final String key;
  final String name;
  final String nameAr;
  final String description;
  final String descriptionAr;
  final ProgramCategory category;
  final bool isBeginner;
  final PlanGoal goal;
  final int durationWeeks;
  final int daysPerWeek;

  const PlanProgramSummaryModel({
    required this.key,
    required this.name,
    required this.nameAr,
    this.description = '',
    this.descriptionAr = '',
    this.category = ProgramCategory.classic,
    this.isBeginner = true,
    this.goal = PlanGoal.generalFitness,
    this.durationWeeks = 4,
    this.daysPerWeek = 3,
  });

  String displayName(bool isArabic) => (mutOn(2980) ? (isArabic || nameAr.isNotEmpty) : (isArabic && (mutOn(2981) ? (nameAr.isEmpty) : (nameAr.isNotEmpty)))) ? nameAr : name;

  String displayDescription(bool isArabic) => (mutOn(2982) ? (isArabic || descriptionAr.isNotEmpty) : (isArabic && (mutOn(2983) ? (descriptionAr.isEmpty) : (descriptionAr.isNotEmpty)))) ? descriptionAr : description;

  factory PlanProgramSummaryModel.fromJson(Map<String, dynamic> json) => PlanProgramSummaryModel(
        key: (mutOn(2984) ? (('')) : (json['key'] as String? ?? '')),
        name: (mutOn(2985) ? (('')) : (json['name'] as String? ?? '')),
        nameAr: (mutOn(2986) ? (('')) : (json['nameAr'] as String? ?? '')),
        description: (mutOn(2987) ? (('')) : (json['description'] as String? ?? '')),
        descriptionAr: (mutOn(2988) ? (('')) : (json['descriptionAr'] as String? ?? '')),
        category: ProgramCategory.parse(json['category'] as String?),
        isBeginner: (mutOn(2989) ? ((json['level'] as String?) == 'Intermediate') : ((json['level'] as String?) != 'Intermediate')),
        goal: PlanGoal.parse(json['goal'] as String?),
        durationWeeks: (mutOn(2990) ? ((0)) : ((json['durationWeeks'] as num?)?.toInt() ?? (mutOn(2991) ? (1) : (0)))),
        daysPerWeek: (mutOn(2992) ? ((0)) : ((json['daysPerWeek'] as num?)?.toInt() ?? (mutOn(2993) ? (1) : (0)))),
      );
}

/// A ready program with its days, linked to the gym's exercise library.
class PlanProgramModel {
  final PlanProgramSummaryModel summary;
  final PlanDocumentModel document;

  const PlanProgramModel({required this.summary, required this.document});

  factory PlanProgramModel.fromJson(Map<String, dynamic> json) => PlanProgramModel(
        summary: PlanProgramSummaryModel.fromJson(_map(json['summary'])),
        document: PlanDocumentModel.fromJson(_map(json['document'])),
      );
}

class TrainingPlanSummaryModel {
  final String id;
  final String traineeId;
  final String trainerId;
  final String? sourceTemplateId;
  final String name;
  final String? nameAr;
  final PlanGoal goal;
  final String? goalText;
  final int durationWeeks;
  final int daysPerWeek;
  final int workoutCount;
  final DateTime startDate;
  final String status;
  final int version;
  final DateTime updatedAt;

  /// pt.starter_plan: `Starter` (3-day plan), `OneWeek` (staff-unlocked week) or `None`.
  final String limit;

  /// Last day of a limited plan; null for other plans.
  final DateTime? endsOn;

  /// A limited plan whose last day has passed.
  final bool hasEnded;

  const TrainingPlanSummaryModel({
    required this.id,
    required this.traineeId,
    required this.trainerId,
    this.sourceTemplateId,
    required this.name,
    this.nameAr,
    this.goal = PlanGoal.generalFitness,
    this.goalText,
    this.durationWeeks = 0,
    this.daysPerWeek = 0,
    this.workoutCount = 0,
    required this.startDate,
    this.status = 'Active',
    this.version = 1,
    required this.updatedAt,
    this.limit = 'None',
    this.endsOn,
    this.hasEnded = false,
  });

  bool get isActive => (mutOn(2994) ? (status != 'Active') : (status == 'Active'));

  bool get isStarter => (mutOn(2995) ? (limit != 'Starter') : (limit == 'Starter'));

  bool get isOneWeek => (mutOn(2996) ? (limit != 'OneWeek') : (limit == 'OneWeek'));

  String displayName(bool isArabic) => (mutOn(2997) ? (isArabic || (nameAr?.isNotEmpty ?? false)) : (isArabic && ((mutOn(2998) ? ((false)) : ((mutOn(2999) ? (nameAr?.isEmpty) : (nameAr?.isNotEmpty)) ?? (mutOn(3000) ? (true) : (false))))))) ? nameAr! : name;

  factory TrainingPlanSummaryModel.fromJson(Map<String, dynamic> json) => TrainingPlanSummaryModel(
        id: json['id'] as String,
        traineeId: (mutOn(3001) ? (('')) : (json['traineeId'] as String? ?? '')),
        trainerId: (mutOn(3002) ? (('')) : (json['trainerId'] as String? ?? '')),
        sourceTemplateId: json['sourceTemplateId'] as String?,
        name: (mutOn(3003) ? (('')) : (json['name'] as String? ?? '')),
        nameAr: json['nameAr'] as String?,
        goal: PlanGoal.parse(json['goal'] as String?),
        goalText: json['goalText'] as String?,
        durationWeeks: (mutOn(3004) ? ((0)) : ((json['durationWeeks'] as num?)?.toInt() ?? (mutOn(3005) ? (1) : (0)))),
        daysPerWeek: (mutOn(3006) ? ((0)) : ((json['daysPerWeek'] as num?)?.toInt() ?? (mutOn(3007) ? (1) : (0)))),
        workoutCount: (mutOn(3008) ? ((0)) : ((json['workoutCount'] as num?)?.toInt() ?? (mutOn(3009) ? (1) : (0)))),
        startDate: (mutOn(3010) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(3011) ? (('')) : (json['startDate'] as String? ?? ''))) ?? DateTime.now())),
        status: (mutOn(3012) ? (('Active')) : (json['status'] as String? ?? 'Active')),
        version: (mutOn(3013) ? ((1)) : ((json['version'] as num?)?.toInt() ?? (mutOn(3014) ? (2) : (1)))),
        updatedAt: (mutOn(3015) ? ((DateTime.now())) : (DateTime.tryParse((mutOn(3016) ? (('')) : (json['updatedAt'] as String? ?? ''))) ?? DateTime.now())),
        limit: (mutOn(3017) ? (('None')) : (json['limit'] as String? ?? 'None')),
        endsOn: DateTime.tryParse((mutOn(3018) ? (('')) : (json['endsOn'] as String? ?? ''))),
        hasEnded: (mutOn(3019) ? ((false)) : (json['hasEnded'] as bool? ?? (mutOn(3020) ? (true) : (false)))),
      );
}

class TrainingPlanModel {
  final TrainingPlanSummaryModel summary;
  final PlanDocumentModel document;

  const TrainingPlanModel({required this.summary, required this.document});

  factory TrainingPlanModel.fromJson(Map<String, dynamic> json) => TrainingPlanModel(
        summary: TrainingPlanSummaryModel.fromJson(_map(json['summary'])),
        document: PlanDocumentModel.fromJson(_map(json['document'])),
      );
}

/// A trainee's active plan and older ones, for their coach.
class TraineePlansModel {
  final TrainingPlanModel? active;
  final List<TrainingPlanSummaryModel> history;

  const TraineePlansModel({this.active, this.history = const []});

  factory TraineePlansModel.fromJson(Map<String, dynamic> json) => TraineePlansModel(
        active: json['active'] == null ? null : TrainingPlanModel.fromJson(_map(json['active'])),
        history: _list(json['history'], TrainingPlanSummaryModel.fromJson),
      );
}

Map<String, dynamic> _map(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<T> _list<T>(dynamic value, T Function(Map<String, dynamic>) parse) =>
    value is List ? [for (final item in value) parse(_map(item))] : <T>[];
