import 'arabic_words.dart';
import 'exercise_matcher.dart';

/// A name as it is compared: «السحب العالى» and «سحب عالي» are the same.
String plainExerciseName(String? name) => ArabicWords.split(name ?? '').map(ArabicWords.withoutThe).join(' ');

/// The gym's library, for a name the coach writes by hand: which exercise it already is.
class LibraryNames {
  final ExerciseMatcher _matcher;
  final Map<String, LibraryName> _written;

  LibraryNames(Iterable<LibraryName> library)
      : _matcher = ExerciseMatcher(library),
        _written = {
          for (final e in library) ...{plainExerciseName(e.name): e, if (e.nameAr != null) plainExerciseName(e.nameAr): e},
        };

  static const _shortestName = 3;

  /// What [typed] may mean, likeliest first.
  List<LibraryName> suggest(String typed) {
    if (typed.trim().length < _shortestName) return const [];
    final match = _matcher.match(ArabicWords.split(typed));
    return {
      if (_written[plainExerciseName(typed)] case final written?) written,
      if (match.exercise case final exercise? when match.certainty != NameMatch.none) exercise,
      ...match.alternatives,
    }.toList();
  }

  /// One key for one exercise, however its name was written: by what it most likely means.
  String keyOf(String name) => plainExerciseName(suggest(name).firstOrNull?.name ?? name);
}
