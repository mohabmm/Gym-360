import 'package:gymapp_core/gymapp_core.dart';

/// The meals of a day in the order they are eaten.
const mealTypeOrder = ['breakfast', 'lunch', 'dinner', 'snack'];

String _mealKey(String mealType) => mealType.trim().toLowerCase();

/// The day's entries by meal, in eating order. The server names a meal "Breakfast" and the
/// screen asked for 'breakfast', so nothing matched and the log never listed what was eaten.
/// A meal type the app does not know comes last, so no entry is ever dropped.
Map<String, List<FoodLogEntryModel>> entriesByMeal(List<FoodLogEntryModel> entries) {
  final types = {...mealTypeOrder, for (final e in entries) _mealKey(e.mealType)};
  return {
    for (final type in types)
      if (entries.any((e) => _mealKey(e.mealType) == type))
        type: entries.where((e) => _mealKey(e.mealType) == type).toList(),
  };
}

/// "الإفطار" / "Breakfast"; an unknown type is shown as the server sent it.
String mealTypeLabel(String type, bool isArabic) => switch (_mealKey(type)) {
      'breakfast' => isArabic ? 'الإفطار' : 'Breakfast',
      'lunch' => isArabic ? 'الغداء' : 'Lunch',
      'dinner' => isArabic ? 'العشاء' : 'Dinner',
      'snack' => isArabic ? 'وجبة خفيفة' : 'Snack',
      _ => type,
    };
