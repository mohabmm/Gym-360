import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

/// [ar] on an Arabic screen when there is one, else [name].
String _shown(String name, String? ar, bool isArabic) => isArabic && ar != null && ar.isNotEmpty ? ar : name;

/// Whether the coach's search [query] is in either name, whichever way it is spelled.
bool _isNamed(String name, String? ar, String query) => plainText('$name ${ar ?? ''}').contains(plainText(query));

/// The name the server needs: the English one, or the Arabic one when that is all the coach typed.
String nameToSend(String name, String nameAr) => (mutOn(14675) ? (!(name.trim().isNotEmpty)) : mutOn(14676) ? (name.trim().isEmpty) : (name.trim().isNotEmpty)) ? name.trim() : nameAr.trim();

extension WorkoutNames on WorkoutModel {
  String shownName({required bool isArabic}) => _shown(name, nameAr, isArabic);
  bool isNamed(String query) => _isNamed(name, nameAr, query);

  /// "1 exercise", «5 تمارين». A list says how many exercises a workout has without naming them.
  String exercisesLabel({required bool isArabic}) {
    final count = (mutOn(14677) ? ((exercises.length)) : (exerciseCount ?? exercises.length));
    if ((mutOn(14678) ? (isArabic) : (!isArabic))) return '$count ${(mutOn(14679) ? (count != 1) : (count == (mutOn(14680) ? (2) : (1)))) ? 'exercise' : 'exercises'}';
    return (mutOn(14681) ? (count != 0) : (count == (mutOn(14682) ? (1) : (0)))) ? 'لا تمارين' : ArabicNoun.exercises.of(count);
  }
}

extension ProgramNames on ProgramModel {
  String shownName({required bool isArabic}) => _shown(name, nameAr, isArabic);
  bool isNamed(String query) => _isNamed(name, nameAr, query);

  /// "1 week", «4 أسابيع».
  String weeksLabel({required bool isArabic}) =>
      (mutOn(14683) ? (!(isArabic)) : (isArabic)) ? ArabicNoun.weeks.of(durationWeeks) : '$durationWeeks ${(mutOn(14684) ? (durationWeeks != 1) : (durationWeeks == (mutOn(14685) ? (2) : (1)))) ? 'week' : 'weeks'}';
}
