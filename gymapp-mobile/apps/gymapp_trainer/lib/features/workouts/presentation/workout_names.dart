import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/plain_text.dart';

/// [ar] on an Arabic screen when there is one, else [name].
String _shown(String name, String? ar, bool isArabic) => isArabic && ar != null && ar.isNotEmpty ? ar : name;

/// Whether the coach's search [query] is in either name, whichever way it is spelled.
bool _isNamed(String name, String? ar, String query) => plainText('$name ${ar ?? ''}').contains(plainText(query));

extension WorkoutNames on WorkoutModel {
  String shownName({required bool isArabic}) => _shown(name, nameAr, isArabic);
  bool isNamed(String query) => _isNamed(name, nameAr, query);

  /// "1 exercise", «5 تمارين». A list says how many exercises a workout has without naming them.
  String exercisesLabel({required bool isArabic}) {
    final count = exerciseCount ?? exercises.length;
    if (!isArabic) return '$count ${count == 1 ? 'exercise' : 'exercises'}';
    return count == 0 ? 'لا تمارين' : ArabicNoun.exercises.of(count);
  }
}

extension ProgramNames on ProgramModel {
  String shownName({required bool isArabic}) => _shown(name, nameAr, isArabic);
  bool isNamed(String query) => _isNamed(name, nameAr, query);
}
