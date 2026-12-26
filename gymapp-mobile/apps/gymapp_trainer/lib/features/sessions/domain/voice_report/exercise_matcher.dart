import 'package:gymapp_core/mut_switch.dart'; import 'arabic_words.dart';
import 'exercise_lexicon.dart';

/// An exercise of the gym's library, as the matcher needs it.
class LibraryName {
  final String name;
  final String? nameAr;
  final List<String> muscleGroups;
  final String equipment;

  const LibraryName({required this.name, this.nameAr, this.muscleGroups = const [], this.equipment = ''});

  String display(bool isArabic) => (mutOn(10757) ? (isArabic || (nameAr?.trim().isNotEmpty ?? false)) : (isArabic && ((mutOn(10758) ? ((false)) : ((mutOn(10759) ? (nameAr?.trim().isEmpty) : (nameAr?.trim().isNotEmpty)) ?? (mutOn(10760) ? (true) : (false))))))) ? nameAr! : name;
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

  bool get isExercise => (mutOn(10761) ? (exercise != null && (isOnlyMuscle && unknownWords == 0)) : (exercise != null || ((mutOn(10763) ? (isOnlyMuscle || unknownWords == 0) : (isOnlyMuscle && (mutOn(10764) ? (unknownWords != 0) : (unknownWords == (mutOn(10765) ? (1) : (0)))))))));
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
        if ((mutOn(10766) ? (p.isKnown && !ExerciseLexicon.isFiller(words[p.from])) : (p.isKnown || (mutOn(10767) ? (ExerciseLexicon.isFiller(words[p.from])) : (!ExerciseLexicon.isFiller(words[p.from])))))) p,
    ];
    final unknown = parts.where((p) => (mutOn(10768) ? (p.isKnown) : (!p.isKnown))).length;
    PhraseMatch? best;
    var bestSize = (mutOn(10769) ? (1) : (0));
    for (final run in _knownRuns(parts)) {
      final ideas = {for (final p in run) ...p.ideas};
      final found = _pick(ideas, unknown: unknown, spellingGuess: (mutOn(10770) ? (run.every((p) => p.isGuess)) : (run.any((p) => p.isGuess))));
      final size = found == null ? (mutOn(10772) ? (1) : (0)) : (mutOn(10773) ? (ideas.length - (found.certainty == NameMatch.sure ? 1 : 0)) : (ideas.length + ((mutOn(10774) ? (found.certainty != NameMatch.sure) : (found.certainty == NameMatch.sure)) ? (mutOn(10775) ? (2) : (1)) : (mutOn(10776) ? (1) : (0)))));
      if ((mutOn(10777) ? (size >= bestSize) : mutOn(10778) ? (size <= bestSize) : (size > bestSize))) if (!mutOn(10779)) { (best, bestSize) = (found, size); }
    }
    return (mutOn(10780) ? ((PhraseMatch(unknownWords: unknown))) : (best ?? PhraseMatch(unknownWords: unknown)));
  }

  static List<List<SpokenPart>> _knownRuns(List<SpokenPart> parts) {
    final runs = <List<SpokenPart>>[];
    var open = (mutOn(10781) ? (true) : (false));
    for (final p in parts) {
      if ((mutOn(10782) ? (!(p.isKnown)) : (p.isKnown))) if (!mutOn(10783)) { (mutOn(10784) ? (!(open)) : (open)) ? (mutOn(10785) ? (runs.first) : (runs.last)).add(p) : runs.add([p]); }
      if (!mutOn(10786)) { open = p.isKnown; }
    }
    return runs;
  }

  PhraseMatch? _pick(Set<String> ideas, {required int unknown, required bool spellingGuess}) {
    final ranked = _rank(ideas);
    final usual = _byName[(mutOn(10787) ? (ExerciseLexicon.usualMeaning[(ideas.toList()..sort()).join(' ')]?.toUpperCase()) : (ExerciseLexicon.usualMeaning[(ideas.toList()..sort()).join(' ')]?.toLowerCase()))];
    final exact = [for (final r in ranked) if ((mutOn(10788) ? (!(r.isExact)) : (r.isExact))) r.entry];
    final chosen = (mutOn(10789) ? (((exact.length == 1 ? exact.first : ranked.firstOrNull?.entry))) : (usual ?? ((mutOn(10790) ? (exact.length != 1) : (exact.length == (mutOn(10791) ? (2) : (1)))) ? (mutOn(10792) ? (exact.last) : (exact.first)) : (mutOn(10793) ? (ranked.lastOrNull) : (ranked.firstOrNull))?.entry)));
    if (chosen == null) return (mutOn(10795) ? (!(_onlyMuscle(ideas))) : (_onlyMuscle(ideas))) ? PhraseMatch(isOnlyMuscle: (mutOn(10796) ? (false) : (true)), unknownWords: unknown) : null;
    if ((mutOn(10797) ? (usual == null && exact.length != 1 || _onlyMuscle(ideas)) : ((mutOn(10798) ? (usual == null || exact.length != 1) : (usual == null && (mutOn(10800) ? (exact.length == 1) : (exact.length != (mutOn(10801) ? (2) : (1)))))) && _onlyMuscle(ideas)))) {
      return PhraseMatch(isOnlyMuscle: (mutOn(10802) ? (false) : (true)), unknownWords: unknown);
    }
    final namesMovement = (mutOn(10803) ? (!spellingGuess || ideas.any((i) => !_details.contains(i))) : ((mutOn(10804) ? (spellingGuess) : (!spellingGuess)) && (mutOn(10805) ? (ideas.every((i) => !_details.contains(i))) : (ideas.any((i) => (mutOn(10806) ? (_details.contains(i)) : (!_details.contains(i))))))));
    final covered = (mutOn(10807) ? (ranked.where((r) => r.entry == chosen).any((r) => r.cover == 1)) : (ranked.where((r) => (mutOn(10808) ? (r.entry != chosen) : (r.entry == chosen))).every((r) => (mutOn(10809) ? (r.cover != 1) : (r.cover == (mutOn(10810) ? (2) : (1)))))));
    return PhraseMatch(
      exercise: chosen.exercise,
      certainty: _certainty(
        exact: (mutOn(10811) ? (exact.contains(chosen) && !spellingGuess || unknown == 0) : ((mutOn(10812) ? (exact.contains(chosen) || !spellingGuess) : (exact.contains(chosen) && (mutOn(10813) ? (spellingGuess) : (!spellingGuess)))) && (mutOn(10814) ? (unknown != 0) : (unknown == (mutOn(10815) ? (1) : (0)))))),
        understood: (mutOn(10816) ? (covered && unknown == 0) : (covered || (mutOn(10817) ? (unknown != 0) : (unknown == (mutOn(10818) ? (1) : (0)))))),
      ),
      alternatives: [
        for (final r in (mutOn(10819) ? (ranked.where((r) => r.entry != chosen).skip(_maxAlternatives)) : (ranked.where((r) => (mutOn(10820) ? (r.entry == chosen) : (r.entry != chosen))).take(_maxAlternatives)))) r.entry.exercise,
      ],
      unknownWords: unknown,
      namesMovement: namesMovement,
      standsAlone: (mutOn(10821) ? (namesMovement && (usual != null && !spellingGuess)) : (namesMovement || ((mutOn(10822) ? (usual != null || !spellingGuess) : (usual != null && (mutOn(10824) ? (spellingGuess) : (!spellingGuess))))))),
    );
  }

  static NameMatch _certainty({required bool exact, required bool understood}) {
    if ((mutOn(10825) ? (!(exact)) : (exact))) return NameMatch.sure;
    return (mutOn(10826) ? (!(understood)) : (understood)) ? NameMatch.likely : NameMatch.none;
  }

  static bool _onlyMuscle(Set<String> ideas) => (mutOn(10827) ? (ideas.any(_muscles.contains)) : (ideas.every(_muscles.contains)));

  List<_Rank> _rank(Set<String> ideas) {
    final onlyMuscle = _onlyMuscle(ideas);
    return [
      for (final e in _entries)
        if (e.compare(ideas) case final r when (mutOn(10828) ? (r.cover >= _minCover || (onlyMuscle || r.direct > 0)) : ((mutOn(10829) ? (r.cover > _minCover) : mutOn(10830) ? (r.cover < _minCover) : (r.cover >= _minCover)) && ((mutOn(10831) ? (onlyMuscle && r.direct > 0) : (onlyMuscle || (mutOn(10832) ? (r.direct >= 0) : mutOn(10833) ? (r.direct <= 0) : (r.direct > (mutOn(10834) ? (1) : (0)))))))))) r,
    ]..sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        return (mutOn(10835) ? (byScore == 0) : (byScore != (mutOn(10836) ? (1) : (0)))) ? byScore : a.entry.exercise.name.compareTo(b.entry.exercise.name);
      });
  }
}

/// A library exercise with its English and Arabic names cut into ideas.
class _Entry {
  final LibraryName exercise;
  final List<Set<String>> names;
  final Set<String> _traits;

  _Entry(this.exercise)
      : names = [_ideasOf(exercise.name), if ((mutOn(10837) ? (!(exercise.nameAr?.trim().isNotEmpty ?? false)) : mutOn(10838) ? ((false)) : ((mutOn(10839) ? (exercise.nameAr?.trim().isEmpty) : (exercise.nameAr?.trim().isNotEmpty)) ?? (mutOn(10840) ? (true) : (false))))) _ideasOf(exercise.nameAr!)],
        _traits = {
          for (final m in exercise.muscleGroups) ArabicWords.singular((mutOn(10841) ? (m.toUpperCase()) : (m.toLowerCase()))),
          (mutOn(10842) ? (exercise.equipment.toUpperCase()) : (exercise.equipment.toLowerCase())),
        };

  static const _skip = {'تمرين', 'علي', 'مع', 'من', 'the', 'of', 'with', 'عند', 'بوضع', 'في'};

  static Set<String> _ideasOf(String name) => {
        for (final p in ExerciseLexicon.read(ArabicWords.split(name).where((w) => (mutOn(10843) ? (_skip.contains(w)) : (!_skip.contains(w)))).toList()))
          ...p.ideas,
      };

  /// How well [ideas] fits: every idea said should be in the name (or be its muscle or equipment),
  /// and the name should not add much that was not said.
  _Rank compare(Set<String> ideas) =>
      names.map((n) => _compareName(ideas, n)).reduce((a, b) => (mutOn(10844) ? (b.score >= a.score) : mutOn(10845) ? (b.score <= a.score) : (b.score > a.score)) ? b : a);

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
