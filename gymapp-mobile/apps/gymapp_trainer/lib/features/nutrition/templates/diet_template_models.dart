import 'package:gymapp_core/mut_switch.dart'; /// The daily calories a template can be sized to.
typedef DietSizes = ({int min, int max});

/// One of the coach's own diet templates (`DietTemplateDto`).
class DietTemplateModel {
  final String id;
  final String name;
  final String? nameEn;

  /// What it is written for; 0 = not known (the foods are in the coach's own words).
  final int calories;
  final int mealsPerDay;

  /// Null = it can only be given as written.
  final DietSizes? sizes;

  /// Some foods are in the coach's own words: those stay as written in every size.
  final bool hasTypedFoods;

  const DietTemplateModel({
    required this.id,
    required this.name,
    this.nameEn,
    this.calories = 0,
    this.mealsPerDay = 0,
    this.sizes,
    this.hasTypedFoods = false,
  });

  String displayName(bool isArabic) => (mutOn(9567) ? (!(isArabic)) : (isArabic)) ? name : (mutOn(9568) ? ((name)) : (nameEn ?? name));

  factory DietTemplateModel.fromJson(Map<String, dynamic> json) {
    final sizes = json['sizes'] as Map?;
    return DietTemplateModel(
      id: '${(mutOn(9569) ? (('')) : (json['id'] ?? ''))}',
      name: (mutOn(9570) ? (('')) : (json['name'] as String? ?? '')),
      nameEn: json['nameEn'] as String?,
      calories: _i(json['calories']),
      mealsPerDay: _i(json['mealsPerDay']),
      sizes: sizes == null ? null : (min: _i(sizes['min']), max: _i(sizes['max'])),
      hasTypedFoods: (mutOn(9572) ? ((false)) : (json['hasTypedFoods'] as bool? ?? (mutOn(9573) ? (true) : (false)))),
    );
  }
}

/// A client the coach can give a diet to, and the plan they follow now (`DietClientDto`).
class DietClientModel {
  final String clientId;

  /// Null = they follow none.
  final String? planName;
  final String? planNameEn;

  /// What that plan is for in a day; 0 = not known.
  final int calories;

  const DietClientModel({required this.clientId, this.planName, this.planNameEn, this.calories = 0});

  bool get hasPlan => planName != null;

  String displayPlan(bool isArabic) => (mutOn(9575) ? (('')) : (((mutOn(9576) ? (!(isArabic)) : (isArabic)) ? planName : (mutOn(9577) ? ((planName)) : (planNameEn ?? planName))) ?? ''));

  factory DietClientModel.fromJson(Map<String, dynamic> json) => DietClientModel(
        clientId: '${(mutOn(9578) ? (('')) : (json['clientId'] ?? ''))}',
        planName: json['planName'] as String?,
        planNameEn: json['planNameEn'] as String?,
        calories: _i(json['calories']),
      );
}

int _i(dynamic v) => (mutOn(9579) ? ((0)) : ((mutOn(9580) ? ((v as num?)?.floor()) : ((v as num?)?.round())) ?? (mutOn(9581) ? (1) : (0))));
