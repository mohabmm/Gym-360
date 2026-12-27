/// The daily calories a template can be sized to.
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

  String displayName(bool isArabic) => isArabic ? name : nameEn ?? name;

  factory DietTemplateModel.fromJson(Map<String, dynamic> json) {
    final sizes = json['sizes'] as Map?;
    return DietTemplateModel(
      id: '${json['id'] ?? ''}',
      name: json['name'] as String? ?? '',
      nameEn: json['nameEn'] as String?,
      calories: _i(json['calories']),
      mealsPerDay: _i(json['mealsPerDay']),
      sizes: sizes == null ? null : (min: _i(sizes['min']), max: _i(sizes['max'])),
      hasTypedFoods: json['hasTypedFoods'] as bool? ?? false,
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

  String displayPlan(bool isArabic) => (isArabic ? planName : planNameEn ?? planName) ?? '';

  factory DietClientModel.fromJson(Map<String, dynamic> json) => DietClientModel(
        clientId: '${json['clientId'] ?? ''}',
        planName: json['planName'] as String?,
        planNameEn: json['planNameEn'] as String?,
        calories: _i(json['calories']),
      );
}

int _i(dynamic v) => (v as num?)?.round() ?? 0;
