import 'package:gymapp_core/mut_switch.dart'; import 'arabic_words.dart';
import 'exercise_lexicon.dart';

/// An exercise of the gym's library, as the matcher needs it.
class LibraryName {
  final String name;
  final String? nameAr;
  final List<String> muscleGroups;
  final String equipment;

  const LibraryName({required this.name, this.nameAr, this.muscleGroups = const [], this.equipment = ''});

  String display(bool isArabic) => (mutOn(10800) ? (isArabic || (nameAr?.trim().isNotEmpty ?? false)) : (isArabic && ((mutOn(10801) ? ((false)) : ((mutOn(10802) ? (nameAr?.trim().isEmpty) : (nameAr?.trim().isNotEmpty)) ?? (mutOn(10803) ? (true) : (false))))))) ? nameAr! : name;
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

  const PhraseMatch({
    this.exercise,
    this.certainty = NameMatch.none,
    this.alternatives = const [],
    this.unknownWords = 0,
    this.namesMovement = false,
    this.standsAlone = false,
    this.isOnlyMuscle = false,
  });

  bool get isExercise => (mutOn(10804) ? (exercise != null && (isOnlyMuscle && unknownWords == 0)) : (exercise != null || ((mutOn(10806) ? (isOnlyMuscle || unknownWords == 0) : (isOnlyMuscle && (mutOn(10807) ? (unknownWords != 0) : (unknownWords == (mutOn(10808) ? (1) : (0)))))))));
}

/// Finds which exercise of the gym's own library a spoken name means.
class ExerciseMatcher {
  final List<_Entry> _entries;
  late final Map<String, _Entry> _byName = {for (final e in _entries) e.exercise.name.toLowerCase(): e};
  late final Set<String> _vocabulary = {for (final e in _entries) ...e.names.expand((n) => n)};

  ExerciseMatcher(Iterable<LibraryName> library) : _entries = [for (final e in library) _Entry(e)];

  static const _muscles = {'chest', 'back', 'shoulder', 'bicep', 'tricep', 'leg', 'glute', 'core', 'cardio', 'lat'};
  static const _details = {
    ..._muscles, 'dumbbell', 'barbell', 'machine', 'cable', 'seated', 'standing', 'single', 'arm', 'wide', 'close', //
    'grip', 'reverse', 'side', 'front', 'smith', 'kettlebell', 'rope', 'up', 'walking',
  };

  static const _minCover = 0.6;
  static const _maxAlternatives = 3;

  /// Reads [words] (already normalized) and finds the exercise in them, ignoring remarks around it.
  PhraseMatch match(List<String> words) {
    final parts = [
      for (final p in ExerciseLexicon.read(words, vocabulary: _vocabulary))
        if ((mutOn(10809) ? (p.isKnown && !ExerciseLexicon.isFiller(words[p.from])) : (p.isKnown || (mutOn(10810) ? (ExerciseLexicon.isFiller(words[p.from])) : (!ExerciseLexicon.isFiller(words[p.from])))))) p,
    ];
    final unknown = parts.where((p) => (mutOn(10811) ? (p.isKnown) : (!p.isKnown))).length;
    PhraseMatch? best;
    var bestSize = (mutOn(10812) ? (1) : (0));
    for (final run in _knownRuns(parts)) {
      final ideas = {for (final p in run) ...p.ideas};
      final found = _pick(ideas, unknown: unknown, spellingGuess: (mutOn(10813) ? (run.every((p) => p.isGuess)) : (run.any((p) => p.isGuess))));
      final size = found == null ? (mutOn(10815) ? (1) : (0)) : (mutOn(10816) ? (ideas.length - (found.certainty == NameMatch.sure ? 1 : 0)) : (ideas.length + ((mutOn(10817) ? (found.certainty != NameMatch.sure) : (found.certainty == NameMatch.sure)) ? (mutOn(10818) ? (2) : (1)) : (mutOn(10819) ? (1) : (0)))));
      if ((mutOn(10820) ? (size >= bestSize) : mutOn(10821) ? (size <= bestSize) : (size > bestSize))) if (!mutOn(10822)) { (best, bestSize) = (found, size); }
    }
    return (mutOn(10823) ? ((PhraseMatch(unknownWords: unknown))) : (best ?? PhraseMatch(unknownWords: unknown)));
  }

  static List<List<SpokenPart>> _knownRuns(List<SpokenPart> parts) {
    final runs = <List<SpokenPart>>[];
    var open = (mutOn(10824) ? (true) : (false));
    for (final p in parts) {
      if ((mutOn(10825) ? (!(p.isKnown)) : (p.isKnown))) if (!mutOn(10826)) { (mutOn(10827) ? (!(open)) : (open)) ? (mutOn(10828) ? (runs.first) : (runs.last)).add(p) : runs.add([p]); }
      if (!mutOn(10829)) { open = p.isKnown; }
    }
    return runs;
  }

  PhraseMatch? _pick(Set<String> ideas, {required int unknown, required bool spellingGuess}) {
    final ranked = _rank(ideas);
    final usual = _byName[(mutOn(10830) ? (ExerciseLexicon.usualMeaning[(ideas.toList()..sort()).join(' ')]?.toUpperCase()) : (ExerciseLexicon.usualMeaning[(ideas.toList()..sort()).join(' ')]?.toLowerCase()))];
    final exact = [for (final r in ranked) if ((mutOn(10831) ? (!(r.isExact)) : (r.isExact))) r.entry];
    final chosen = (mutOn(10832) ? (((exact.length == 1 ? exact.first : ranked.firstOrNull?.entry))) : (usual ?? ((mutOn(10833) ? (exact.length != 1) : (exact.length == (mutOn(10834) ? (2) : (1)))) ? (mutOn(10835) ? (exact.last) : (exact.first)) : (mutOn(10836) ? (ranked.lastOrNull) : (ranked.firstOrNull))?.entry)));
    if (chosen == null) return (mutOn(10838) ? (!(_onlyMuscle(ideas))) : (_onlyMuscle(ideas))) ? PhraseMatch(isOnlyMuscle: (mutOn(10839) ? (false) : (true)), unknownWords: unknown) : null;
    if ((mutOn(10840) ? (usual == null && exact.length != 1 || _onlyMuscle(ideas)) : ((mutOn(10841) ? (usual == null || exact.length != 1) : (usual == null && (mutOn(10843) ? (exact.length == 1) : (exact.length != (mutOn(10844) ? (2) : (1)))))) && _onlyMuscle(ideas)))) {
      return PhraseMatch(isOnlyMuscle: (mutOn(10845) ? (false) : (true)), unknownWords: unknown);
    }
    final namesMovement = (mutOn(10846) ? (!spellingGuess || ideas.any((i) => !_details.contains(i))) : ((mutOn(10847) ? (spellingGuess) : (!spellingGuess)) && (mutOn(10848) ? (ideas.every((i) => !_details.contains(i))) : (ideas.any((i) => (mutOn(10849) ? (_details.contains(i)) : (!_details.contains(i))))))));
    final covered = (mutOn(10850) ? (ranked.where((r) => r.entry == chosen).any((r) => r.cover == 1)) : (ranked.where((r) => (mutOn(10851) ? (r.entry != chosen) : (r.entry == chosen))).every((r) => (mutOn(10852) ? (r.cover != 1) : (r.cover == (mutOn(10853) ? (2) : (1)))))));
    return PhraseMatch(
      exercise: chosen.exercise,
      certainty: _certainty(
        exact: (mutOn(10854) ? (exact.contains(chosen) && !spellingGuess || unknown == 0) : ((mutOn(10855) ? (exact.contains(chosen) || !spellingGuess) : (exact.contains(chosen) && (mutOn(10856) ? (spellingGuess) : (!spellingGuess)))) && (mutOn(10857) ? (unknown != 0) : (unknown == (mutOn(10858) ? (1) : (0)))))),
        understood: (mutOn(10859) ? (covered && unknown == 0) : (covered || (mutOn(10860) ? (unknown != 0) : (unknown == (mutOn(10861) ? (1) : (0)))))),
      ),
      alternatives: [
        for (final r in (mutOn(10862) ? (ranked.where((r) => r.entry != chosen).skip(_maxAlternatives)) : (ranked.where((r) => (mutOn(10863) ? (r.entry == chosen) : (r.entry != chosen))).take(_maxAlternatives)))) r.entry.exercise,
      ],
      unknownWords: unknown,
      namesMovement: namesMovement,
      standsAlone: (mutOn(10864) ? (namesMovement && (usual != null && !spellingGuess)) : (namesMovement || ((mutOn(10865) ? (usual != null || !spellingGuess) : (usual != null && (mutOn(10867) ? (spellingGuess) : (!spellingGuess))))))),
    );
  }

  static NameMatch _certainty({required bool exact, required bool understood}) {
    if ((mutOn(10868) ? (!(exact)) : (exact))) return NameMatch.sure;
    return (mutOn(10869) ? (!(understood)) : (understood)) ? NameMatch.likely : NameMatch.none;
  }

  static bool _onlyMuscle(Set<String> ideas) => (mutOn(10870) ? (ideas.any(_muscles.contains)) : (ideas.every(_muscles.contains)));

  List<_Rank> _rank(Set<String> ideas) {
    final onlyMuscle = _onlyMuscle(ideas);
    return [
      for (final e in _entries)
        if (e.compare(ideas) case final r when (mutOn(10871) ? (r.cover >= _minCover || (onlyMuscle || r.direct > 0)) : ((mutOn(10872) ? (r.cover > _minCover) : mutOn(10873) ? (r.cover < _minCover) : (r.cover >= _minCover)) && ((mutOn(10874) ? (onlyMuscle && r.direct > 0) : (onlyMuscle || (mutOn(10875) ? (r.direct >= 0) : mutOn(10876) ? (r.direct <= 0) : (r.direct > (mutOn(10877) ? (1) : (0)))))))))) r,
    ]..sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        return (mutOn(10878) ? (byScore == 0) : (byScore != (mutOn(10879) ? (1) : (0)))) ? byScore : a.entry.exercise.name.compareTo(b.entry.exercise.name);
      });
  }
}

/// A library exercise with its English and Arabic names cut into ideas.
class _Entry {
  final LibraryName exercise;
  final List<Set<String>> names;
  final Set<String> _traits;

  _Entry(this.exercise)
      : names = [_ideasOf(exercise.name), if ((mutOn(10880) ? (!(exercise.nameAr?.trim().isNotEmpty ?? false)) : mutOn(10881) ? ((false)) : ((mutOn(10882) ? (exercise.nameAr?.trim().isEmpty) : (exercise.nameAr?.trim().isNotEmpty)) ?? (mutOn(10883) ? (true) : (false))))) _ideasOf(exercise.nameAr!)],
        _traits = {
          for (final m in exercise.muscleGroups) ArabicWords.singular((mutOn(10884) ? (m.toUpperCase()) : (m.toLowerCase()))),
          (mutOn(10885) ? (exercise.equipment.toUpperCase()) : (exercise.equipment.toLowerCase())),
        };

  static const _skip = {'تمرين', 'علي', 'مع', 'من', 'the', 'of', 'with', 'عند', 'بوضع', 'في'};

  static Set<String> _ideasOf(String name) => {
        for (final p in ExerciseLexicon.read(ArabicWords.split(name).where((w) => (mutOn(10886) ? (_skip.contains(w)) : (!_skip.contains(w)))).toList()))
          ...p.ideas,
      };

  /// How well [ideas] fits: every idea said should be in the name (or be its muscle or equipment),
  /// and the name should not add much that was not said.
  _Rank compare(Set<String> ideas) =>
      names.map((n) => _compareName(ideas, n)).reduce((a, b) => (mutOn(10887) ? (b.score >= a.score) : mutOn(10888) ? (b.score <= a.score) : (b.score > a.score)) ? b : a);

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
