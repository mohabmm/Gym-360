import 'package:gymapp_core/gymapp_core.dart';

/// A food in the day's log, read the way the diet's foods are: the server keeps both under one
/// name, "عربي (English)", with the amount in g, ml or pieces.
DietFoodModel loggedFood(FoodLogEntryModel entry) =>
    DietFoodModel(name: entry.name, quantity: entry.quantity, unit: entry.unit);

/// The name a food is logged under, so it reads right in both languages (a member may change it).
String loggedName(FoodItemModel food) {
  final arabic = food.nameAr?.trim() ?? '';
  return arabic.isEmpty ? food.name : '${_short(arabic)} (${_short(food.name)})';
}

/// Without what the food list adds in brackets: "طعمية (فلافل)" is "طعمية".
String _short(String name) => name.split(' (').first;
