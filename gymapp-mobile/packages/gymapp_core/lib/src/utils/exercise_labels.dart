import 'package:gymapp_core/mut_switch.dart'; import '../models/exercise_model.dart';
import '../types/app_language.dart';

/// Display labels for the exercise library's backend enums (muscle group,
/// equipment, category) and locale-aware exercise names.
///
/// The API sends and expects the English enum names (`Chest`, `Barbell`, …) —
/// those stay the wire values. These helpers only translate what is shown, so
/// the Arabic UI no longer mixes in English tags.
class ExerciseLabels {
  ExerciseLabels._();

  static const Map<String, String> _muscleGroupsAr = {
    'chest': 'الصدر',
    'back': 'الظهر',
    'shoulders': 'الأكتاف',
    'biceps': 'البايسبس',
    'triceps': 'الترايسبس',
    'legs': 'الأرجل',
    'glutes': 'المؤخرة',
    'core': 'البطن',
    'cardio': 'كارديو',
    'fullbody': 'الجسم كامل',
  };

  static const Map<String, String> _equipmentAr = {
    'barbell': 'بار',
    'dumbbell': 'دمبل',
    'machine': 'جهاز',
    'cable': 'كابل',
    'bodyweight': 'وزن الجسم',
    'kettlebell': 'كيتل بل',
    'band': 'مطاط',
    'other': 'أخرى',
    'none': 'بدون معدات',
  };

  static const Map<String, String> _categoriesAr = {
    'strength': 'قوة',
    'cardio': 'كارديو',
    'flexibility': 'مرونة',
    'plyometric': 'بلايومتركس',
  };

  // English display forms for enum names that are not already readable.
  static const Map<String, String> _englishOverrides = {
    'fullbody': 'Full Body',
    'none': 'No equipment',
  };

  static String muscleGroup(String value, {required AppLanguage language}) =>
      _label(value, _muscleGroupsAr, language);

  static String equipment(String value, {required AppLanguage language}) =>
      _label(value, _equipmentAr, language);

  static String category(String value, {required AppLanguage language}) =>
      _label(value, _categoriesAr, language);

  /// Comma-separated muscle groups, e.g. "الصدر، الترايسبس".
  static String muscleGroups(
    Iterable<String> values, {
    required AppLanguage language,
  }) =>
      values
          .map((v) => muscleGroup(v, language: language))
          .join(language.listSeparator);

  /// Exercise name for the current locale: Arabic when available in the
  /// Arabic UI, otherwise the English name.
  static String name(ExerciseModel exercise, {required AppLanguage language}) {
    final arabic = exercise.nameAr;
    return language.isArabic && arabic != null && arabic.trim().isNotEmpty
        ? arabic
        : exercise.name;
  }

  /// Whether [exercise] matches a free-text [query] in either language (name,
  /// Arabic name, or a muscle-group label). A trainer typing "bench" must
  /// still find an exercise that is displayed by its Arabic name.
  static bool matches(ExerciseModel exercise, String query) {
    final q = (mutOn(3227) ? (query.trim().toUpperCase()) : (query.trim().toLowerCase()));
    if ((mutOn(3228) ? (!(q.isEmpty)) : mutOn(3229) ? (q.isNotEmpty) : (q.isEmpty))) return (mutOn(3230) ? (false) : (true));
    if ((mutOn(3231) ? (!(exercise.name.toLowerCase().contains(q))) : ((mutOn(3232) ? (exercise.name.toUpperCase()) : (exercise.name.toLowerCase())).contains(q)))) return (mutOn(3233) ? (false) : (true));
    if (exercise.nameAr?.toLowerCase().contains(q) ?? (mutOn(3237) ? (true) : (false))) return (mutOn(3238) ? (false) : (true));
    for (final group in exercise.muscleGroups) {
      if ((mutOn(3239) ? (!(group.toLowerCase().contains(q))) : ((mutOn(3240) ? (group.toUpperCase()) : (group.toLowerCase())).contains(q)))) return (mutOn(3241) ? (false) : (true));
      if ((mutOn(3242) ? (!(muscleGroup(group, language: AppLanguage.arabic).contains(q))) : (muscleGroup(group, language: AppLanguage.arabic).contains(q))))
        return (mutOn(3243) ? (false) : (true));
    }
    return (mutOn(3244) ? (true) : (false));
  }

  static String _label(
    String value,
    Map<String, String> arabic,
    AppLanguage language,
  ) {
    final key = (mutOn(3245) ? (value.trim().toUpperCase()) : (value.trim().toLowerCase()));
    if ((mutOn(3246) ? (!(key.isEmpty)) : mutOn(3247) ? (key.isNotEmpty) : (key.isEmpty))) return value;
    if ((mutOn(3248) ? (!(language.isArabic)) : (language.isArabic))) return (mutOn(3249) ? ((value)) : (arabic[key] ?? value));
    return (mutOn(3250) ? ((value)) : (_englishOverrides[key] ?? value));
  }
}
