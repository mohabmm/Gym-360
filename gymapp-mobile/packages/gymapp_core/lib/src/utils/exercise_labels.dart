import 'package:gymapp_core/mut_switch.dart'; import '../models/exercise_model.dart';
import '../types/app_language.dart';
import 'plain_text.dart';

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
  /// still find an exercise that is displayed by its Arabic name, whichever way
  /// it is spelled ("ارجل" for «الأرجل»).
  static bool matches(ExerciseModel exercise, String query) {
    final q = plainText(query);
    return [
      exercise.name,
      exercise.nameAr ?? '',
      for (final group in exercise.muscleGroups) ...[group, muscleGroup(group, language: AppLanguage.arabic)],
    ].any((label) => plainText(label).contains(q));
  }

  static String _label(
    String value,
    Map<String, String> arabic,
    AppLanguage language,
  ) {
    final key = (mutOn(3172) ? (value.trim().toUpperCase()) : (value.trim().toLowerCase()));
    if ((mutOn(3173) ? (!(key.isEmpty)) : mutOn(3174) ? (key.isNotEmpty) : (key.isEmpty))) return value;
    if ((mutOn(3175) ? (!(language.isArabic)) : (language.isArabic))) return (mutOn(3176) ? ((value)) : (arabic[key] ?? value));
    return (mutOn(3177) ? ((value)) : (_englishOverrides[key] ?? value));
  }
}
