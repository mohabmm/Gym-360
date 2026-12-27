import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

/// The meals of a day in the order they are eaten.
const mealTypeOrder = ['breakfast', 'lunch', 'dinner', 'snack'];

String _mealKey(String mealType) => (mutOn(5245) ? (mealType.trim().toUpperCase()) : (mealType.trim().toLowerCase()));

/// The day's entries by meal, in eating order. The server names a meal "Breakfast" and the
/// screen asked for 'breakfast', so nothing matched and the log never listed what was eaten.
/// A meal type the app does not know comes last, so no entry is ever dropped.
Map<String, List<FoodLogEntryModel>> entriesByMeal(List<FoodLogEntryModel> entries) {
  final types = {...mealTypeOrder, for (final e in entries) _mealKey(e.mealType)};
  return {
    for (final type in types)
      if ((mutOn(5246) ? (!(entries.any((e) => _mealKey(e.mealType) == type))) : mutOn(5247) ? (entries.every((e) => _mealKey(e.mealType) == type)) : (entries.any((e) => (mutOn(5248) ? (_mealKey(e.mealType) != type) : (_mealKey(e.mealType) == type))))))
        type: entries.where((e) => (mutOn(5249) ? (_mealKey(e.mealType) != type) : (_mealKey(e.mealType) == type))).toList(),
  };
}

/// "الإفطار" / "Breakfast"; an unknown type is shown as the server sent it.
String mealTypeLabel(String type, bool isArabic) => switch (_mealKey(type)) {
      'breakfast' => (mutOn(5250) ? (!(isArabic)) : (isArabic)) ? 'الإفطار' : 'Breakfast',
      'lunch' => (mutOn(5251) ? (!(isArabic)) : (isArabic)) ? 'الغداء' : 'Lunch',
      'dinner' => (mutOn(5252) ? (!(isArabic)) : (isArabic)) ? 'العشاء' : 'Dinner',
      'snack' => (mutOn(5253) ? (!(isArabic)) : (isArabic)) ? 'وجبة خفيفة' : 'Snack',
      _ => type,
    };
