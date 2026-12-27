import '../models/body_metric_model.dart';

/// What the member is training for (backend `ProgressGoalType`).
enum ProgressGoalType {
  loseFat('LoseFat'),
  buildMuscle('BuildMuscle'),
  generalFitness('GeneralFitness');

  const ProgressGoalType(this.apiValue);

  /// Value sent to and received from the API.
  final String apiValue;

  static ProgressGoalType? tryParse(String? raw) {
    if (raw == null) return null;
    for (final g in values) {
      if (g.apiValue.toLowerCase() == raw.toLowerCase()) return g;
    }
    return null;
  }
}

/// pt.goal_roadmap: what the member trains toward (backend `GoalEventType`).
enum GoalEventType {
  wedding('Wedding'),
  summer('Summer'),
  ramadan('Ramadan'),
  health('Health'),
  other('Other');

  const GoalEventType(this.apiValue);

  final String apiValue;

  static GoalEventType? tryParse(String? raw) {
    if (raw == null) return null;
    for (final e in values) {
      if (e.apiValue.toLowerCase() == raw.toLowerCase()) return e;
    }
    return null;
  }
}

/// The body weights the app believes, in kg. An old goal can hold a typed "2": it is no target.
abstract final class BodyWeightRange {
  static const double min = 30;
  static const double max = 250;

  static bool holds(double? kg) => kg != null && kg >= min && kg <= max;
}

/// Backend `ProgressGoalDto`. The event and expected fields are pt.goal_roadmap.
class ProgressGoalModel {
  final ProgressGoalType goal;
  final double? targetWeight;
  final String setBy;
  final DateTime? updatedAt;

  final GoalEventType? eventType;
  final DateTime? eventDate;
  final String? eventLabel;

  /// The coach's expected change by the event date, in kg (always positive); null = not set.
  final double? expectedMinKg;
  final double? expectedMaxKg;
  final String? expectedSetBy;

  const ProgressGoalModel({
    required this.goal,
    this.targetWeight,
    this.setBy = '',
    this.updatedAt,
    this.eventType,
    this.eventDate,
    this.eventLabel,
    this.expectedMinKg,
    this.expectedMaxKg,
    this.expectedSetBy,
  });

  /// The target weight when it is a believable body weight; null otherwise.
  double? get realTarget => BodyWeightRange.holds(targetWeight) ? targetWeight : null;

  bool get hasEvent => eventType != null && eventDate != null;

  bool get hasCoachRange => expectedMinKg != null && expectedMaxKg != null;

  /// Null when the goal value is unknown (treated as "no goal").
  static ProgressGoalModel? tryFromJson(Object? json) {
    if (json is! Map) return null;
    final goal = ProgressGoalType.tryParse(json['goal']?.toString());
    if (goal == null) return null;
    return ProgressGoalModel(
      goal: goal,
      targetWeight: (json['targetWeight'] as num?)?.toDouble(),
      setBy: json['setBy']?.toString() ?? '',
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
      eventType: GoalEventType.tryParse(json['eventType']?.toString()),
      eventDate: DateTime.tryParse(json['eventDate']?.toString() ?? ''),
      eventLabel: _text(json['eventLabel']),
      expectedMinKg: (json['expectedMinKg'] as num?)?.toDouble(),
      expectedMaxKg: (json['expectedMaxKg'] as num?)?.toDouble(),
      expectedSetBy: _text(json['expectedSetBy']),
    );
  }

  static String? _text(Object? raw) {
    final value = raw?.toString().trim();
    return value == null || value.isEmpty ? null : value;
  }
}

/// Backend `ProgressJourneyResponse` from `GET /progress/journey` and
/// `GET /progress/clients/{id}/journey`: every entry since day one + the goal.
class ProgressJourneyModel {
  final String userId;
  final List<BodyMetricEntryModel> entries;
  final ProgressGoalModel? goal;

  const ProgressJourneyModel({required this.userId, required this.entries, this.goal});

  factory ProgressJourneyModel.fromJson(Map<String, dynamic> json) {
    final raw = json['entries'];
    return ProgressJourneyModel(
      userId: json['userId']?.toString() ?? '',
      entries: raw is List
          ? raw.map((e) => BodyMetricEntryModel.fromJson(Map<String, dynamic>.from(e as Map))).toList()
          : const [],
      goal: ProgressGoalModel.tryFromJson(json['goal']),
    );
  }
}
