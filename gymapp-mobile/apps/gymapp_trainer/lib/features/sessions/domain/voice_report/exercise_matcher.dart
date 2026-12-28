import 'arabic_words.dart';
import 'exercise_lexicon.dart';

/// An exercise of the gym's library, as the matcher needs it.
class LibraryName {
  final String name;
  final String? nameAr;
  final List<String> muscleGroups;
  final String equipment;

  const LibraryName({required this.name, this.nameAr, this.muscleGroups = const [], this.equipment = ''});

  String display(bool isArabic) => isArabic && (nameAr?.trim().isNotEmpty ?? false) ? nameAr! : name;
}

/// How sure the reading of a name is.
enum NameMatch {
  /// Said exactly like one library exercise.
  sure,

  /// The likeliest of several, or partly understood: the coach should look.
  likely,

  /// Not in the library (or not understood): the coach picks or types it.
  none,
}

/// What one phrase of the report means as an exercise name.
class PhraseMatch {
  final LibraryName? exercise;
  final NameMatch certainty;

  /// Other library exercises it could be, likeliest first.
  final List<LibraryName> alternatives;

  /// Words that were not understood (fillers aside).
  final int unknownWords;

  /// Names a movement and not only a muscle or a piece of equipment.
  final bool namesMovement;

  /// Enough of a name to stand alone: a movement, or a muscle coaches use as one ("باي", "تراي").
  final bool standsAlone;

  /// Only a muscle ("صدر"): a day's focus more than an exercise.
  final bool isOnlyMuscle;

  /// Every idea of the words is in the exercise's name, so they name no other one.
  final bool isWhole;

  const PhraseMatch({
    this.exercise,
    this.certainty = NameMatch.none,
    this.alternatives = const [],
    this.unknownWords = 0,
    this.namesMovement = false,
    this.standsAlone = false,
    this.isOnlyMuscle = false,
    this.isWhole = false,
  });

  bool get isExercise => exercise != null || (isOnlyMuscle && unknownWords == 0);
}

/// Finds which exercise of the gym's own library a spoken name means.
class ExerciseMatcher {
  final List<_Entry> _entries;
  late final Map<String, _Entry> _byName = {for (final e in _entries) e.exercise.name.toLowerCase(): e};
  late final Set<String> _vocabulary = {for (final e in _entries) ...e.names.expand((n) => n)};

  ExerciseMatcher(Iterable<LibraryName> library) : _entries = [for (final e in library) _Entry(e)];

  static const _muscles = {'chest', 'back', 'shoulder', 'bicep', 'tricep', 'leg', 'glute', 'core', 'cardio', 'lat'};
  static const _equipment = {'dumbbell', 'barbell', 'machine', 'cable', 'smith', 'kettlebell', 'rope'};
  static const _details = {..._muscles, ..._howOrWithWhat};
  static const _howOrWithWhat = {
    ..._equipment, 'seated', 'standing', 'single', 'arm', 'wide', 'close', //
    'grip', 'bodyweight', 'reverse', 'side', 'front', 'incline', 'decline', 'hanging', 'lying', 'up', 'walking',
  };

  static const _minCover = 0.6;
  static const _maxAlternatives = 3;

  /// Reads [words] (already normalized) and finds the exercise in them, ignoring remarks around it.
  PhraseMatch match(List<String> words) {
    final parts = [
      for (final p in ExerciseLexicon.read(words, vocabulary: _vocabulary))
        if (p.isKnown || !ExerciseLexicon.isFiller(words[p.from])) p,
    ];
    if (parts.length == 1 && _saysWhereOnly(words[parts.single.from])) return const PhraseMatch(unknownWords: 1);
    final unknown = parts.where((p) => !p.isKnown).length;
    PhraseMatch? best;
    var bestSize = 0;
    for (final run in _knownRuns(parts)) {
      final ideas = {for (final p in run) ...p.ideas};
      final found = _pick(ideas, unknown: unknown, spellingGuess: run.any((p) => p.isGuess));
      final size = found == null ? 0 : ideas.length + (found.certainty == NameMatch.sure ? 1 : 0);
      if (size > bestSize) (best, bestSize) = (found, size);
    }
    return best ?? PhraseMatch(unknownWords: unknown);
  }

  /// "سحب أرضي 3 في 12 وعالي 3 في 12": "عالي" alone is the other pull as often as an incline press.
  static bool _saysWhereOnly(String word) => ArabicWords.bareForms(word).any(const {'عالي', 'علوي'}.contains);

  static List<List<SpokenPart>> _knownRuns(List<SpokenPart> parts) {
    final runs = <List<SpokenPart>>[];
    var open = false;
    for (final p in parts) {
      if (p.isKnown) open ? runs.last.add(p) : runs.add([p]);
      open = p.isKnown;
    }
    return runs;
  }

  PhraseMatch? _pick(Set<String> ideas, {required int unknown, required bool spellingGuess}) {
    final ranked = _rank(ideas);
    final usual = _byName[ExerciseLexicon.usualMeaning[(ideas.toList()..sort()).join(' ')]?.toLowerCase()];
    final exact = [for (final r in ranked) if (r.isExact) r.entry];
    final chosen = usual ?? (exact.length == 1 ? exact.first : ranked.firstOrNull?.entry);
    if (chosen == null) return _onlyMuscle(ideas) ? PhraseMatch(isOnlyMuscle: true, unknownWords: unknown) : null;
    // "نبضه عالي": one word of a name among others that are not is a remark.
    if (unknown > 0 && exact.length != 1 && ideas.every(_howOrWithWhat.contains)) return null;
    if (usual == null && exact.length != 1) {
      if (_onlyMuscle(ideas)) return PhraseMatch(isOnlyMuscle: true, unknownWords: unknown);
      // "بدأنا بالبار": a bar is in a dozen exercises, so it names none of them.
      if (ideas.every(_equipment.contains)) return null;
    }
    final namesMovement = !spellingGuess && ideas.any((i) => !_details.contains(i));
    final covered = ranked.where((r) => r.entry == chosen).every((r) => r.cover == 1);
    return PhraseMatch(
      exercise: chosen.exercise,
      certainty: _certainty(
        exact: exact.contains(chosen) && !spellingGuess && unknown == 0,
        understood: covered || unknown == 0,
      ),
      alternatives: [
        for (final r in ranked.where((r) => r.entry != chosen).take(_maxAlternatives)) r.entry.exercise,
      ],
      unknownWords: unknown,
      namesMovement: namesMovement,
      isWhole: covered,
      standsAlone: namesMovement || (usual != null && !spellingGuess),
    );
  }

  static NameMatch _certainty({required bool exact, required bool understood}) {
    if (exact) return NameMatch.sure;
    return understood ? NameMatch.likely : NameMatch.none;
  }

  static bool _onlyMuscle(Set<String> ideas) => ideas.every(_muscles.contains);

  List<_Rank> _rank(Set<String> ideas) {
    final onlyMuscle = _onlyMuscle(ideas);
    return [
      for (final e in _entries)
        if (e.compare(ideas) case final r when r.cover >= _minCover && (onlyMuscle || r.direct > 0)) r,
    ]..sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        return byScore != 0 ? byScore : a.entry.exercise.name.compareTo(b.entry.exercise.name);
      });
  }
}

/// A library exercise with its English and Arabic names cut into ideas.
class _Entry {
  final LibraryName exercise;
  final List<Set<String>> names;
  final Set<String> _traits;

  _Entry(this.exercise)
      : names = [_ideasOf(exercise.name), if (exercise.nameAr?.trim().isNotEmpty ?? false) _ideasOf(exercise.nameAr!)],
        _traits = {
          for (final m in exercise.muscleGroups) ArabicWords.singular(m.toLowerCase()),
          exercise.equipment.toLowerCase(),
        };

  static const _skip = {'تمرين', 'علي', 'مع', 'من', 'the', 'of', 'with', 'عند', 'بوضع', 'في'};

  static Set<String> _ideasOf(String name) {
    final words = ArabicWords.split(name);
    return {
      for (final p in ExerciseLexicon.read(words))
        // "تمرين" says nothing alone, but "تمرين الضغط" is a push-up.
        if (p.to - p.from > 1 || !_skip.contains(words[p.from])) ...p.ideas,
    };
  }

  /// How well [ideas] fits: every idea said should be in the name (or be its muscle or equipment),
  /// and the name should not add much that was not said.
  _Rank compare(Set<String> ideas) =>
      names.map((n) => _compareName(ideas, n)).reduce((a, b) => b.score > a.score ? b : a);

  _Rank _compareName(Set<String> ideas, Set<String> name) {
    final direct = ideas.where(name.contains).length;
    final byTrait = ideas.where((i) => !name.contains(i) && _traits.contains(i)).length;
    final unsaid = name.where((i) => !ideas.contains(i)).length;
    final cover = (direct + byTrait) / ideas.length;
    return _Rank(
      this,
      score: cover * 10 + direct * 0.2 - unsaid,
      cover: cover,
      direct: direct,
      isExact: direct == ideas.length && unsaid == 0,
    );
  }
}

class _Rank {
  final _Entry entry;
  final double score;
  final double cover;
  final int direct;
  final bool isExact;

  const _Rank(this.entry, {required this.score, required this.cover, required this.direct, required this.isExact});
}
