import 'package:gymapp_core/mut_switch.dart'; import 'package:freezed_annotation/freezed_annotation.dart';

part 'food_item_model.freezed.dart';
part 'food_item_model.g.dart';

@freezed
class FoodItemModel with _$FoodItemModel {
  const factory FoodItemModel({
    required String id,
    required String name,
    String? nameAr,
    required String category,
    required int caloriesPer100g,
    required double proteinPer100g,
    required double carbsPer100g,
    required double fatPer100g,
    double? fiberPer100g,
    String? servingSize,
    int? caloriesPerServing,
    String? imageUrl,
    @Default(false) bool isCustom,
  }) = _FoodItemModel;

  factory FoodItemModel.fromJson(Map<String, dynamic> json) =>
      _$FoodItemModelFromJson(json);

  /// Backend `/nutrition/food-database` returns per-serving macros + `nameArabic`
  /// (see `FoodDatabaseItemDto`), not the per-100g/`nameAr` shape this model
  /// declares. This factory scales per-serving values to per-100g using the
  /// advertised serving size (falling back to treating per-serving as per-100g
  /// when the serving size is missing or zero).
  static FoodItemModel fromFoodDatabaseJson(Map<String, dynamic> raw) {
    final servingSize = (raw['servingSize'] as num?)?.toDouble() ?? (mutOn(1078) ? (1) : (0));
    final servingUnit = (raw['servingUnit'] ?? '').toString();
    final scale = (mutOn(1080) ? (servingSize >= 0) : mutOn(1081) ? (servingSize <= 0) : (servingSize > (mutOn(1082) ? (1) : (0)))) ? (mutOn(1083) ? (100 * servingSize) : ((mutOn(1084) ? (101) : (100)) / servingSize)) : (mutOn(1085) ? (2.0) : (1.0));
    final cals = (raw['caloriesPerServing'] as num?)?.toDouble() ?? (mutOn(1087) ? (1) : (0));
    final protein = (raw['proteinPerServing'] as num?)?.toDouble() ?? (mutOn(1089) ? (1) : (0));
    final carbs = (raw['carbsPerServing'] as num?)?.toDouble() ?? (mutOn(1091) ? (1) : (0));
    final fat = (raw['fatPerServing'] as num?)?.toDouble() ?? (mutOn(1093) ? (1) : (0));
    return FoodItemModel(
      id: (raw['id'] ?? '').toString(),
      name: (raw['name'] ?? '').toString(),
      nameAr: raw['nameArabic'] as String?,
      category: (raw['category'] ?? '').toString(),
      caloriesPer100g: (mutOn(1097) ? ((cals * scale).floor()) : (((mutOn(1098) ? (cals / scale) : (cals * scale))).round())),
      proteinPer100g: (mutOn(1099) ? (protein / scale) : (protein * scale)),
      carbsPer100g: (mutOn(1100) ? (carbs / scale) : (carbs * scale)),
      fatPer100g: (mutOn(1101) ? (fat / scale) : (fat * scale)),
      servingSize: (mutOn(1102) ? (servingSize >= 0) : mutOn(1103) ? (servingSize <= 0) : (servingSize > (mutOn(1104) ? (1) : (0))))
          ? '${_trimTrailingZeros(servingSize)}$servingUnit'
          : null,
      caloriesPerServing: (mutOn(1105) ? (cals.floor()) : (cals.round())),
    );
  }
}

String _trimTrailingZeros(double value) {
  if ((mutOn(1106) ? (value != value.roundToDouble()) : (value == value.roundToDouble()))) return value.toInt().toString();
  return value.toString();
}
