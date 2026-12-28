import 'package:gymapp_core/mut_switch.dart'; import 'arabic_words.dart';
import 'exercise_lexicon.dart';

/// An exercise of the gym's library, as the matcher needs it.
class LibraryName {
  final String name;
  final String? nameAr;
  final List<String> muscleGroups;
  final String equipment;

  const LibraryName({required this.name, this.nameAr, this.muscleGroups = const [], this.equipment = ''});

  String display(bool isArabic) => (mutOn(10692) ? (isArabic || (nameAr?.trim().isNotEmpty ?? false)) : (isArabic && ((mutOn(10693) ? ((false)) : ((mutOn(10694) ? (nameAr?.trim().isEmpty) : (nameAr?.trim().isNotEmpty)) ?? (mutOn(10695) ? (true) : (false))))))) ? nameAr! : name;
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

  bool get isExercise => (mutOn(10696) ? (exercise != null && (isOnlyMuscle && unknownWords == 0)) : (exercise != null || ((mutOn(10698) ? (isOnlyMuscle || unknownWords == 0) : (isOnlyMuscle && (mutOn(10699) ? (unknownWords != 0) : (unknownWords == (mutOn(10700) ? (1) : (0)))))))));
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
        if ((mutOn(10701) ? (p.isKnown && !ExerciseLexicon.isFiller(words[p.from])) : (p.isKnown || (mutOn(10702) ? (ExerciseLexicon.isFiller(words[p.from])) : (!ExerciseLexicon.isFiller(words[p.from])))))) p,
    ];
    if ((mutOn(10703) ? (parts.length == 1 || _saysWhereOnly(words[parts.single.from])) : ((mutOn(10704) ? (parts.length != 1) : (parts.length == (mutOn(10705) ? (2) : (1)))) && _saysWhereOnly(words[parts.single.from])))) return const PhraseMatch(unknownWords: 1);
    final unknown = parts.where((p) => (mutOn(10706) ? (p.isKnown) : (!p.isKnown))).length;
    PhraseMatch? best;
    var bestSize = (mutOn(10707) ? (1) : (0));
    for (final run in _knownRuns(parts)) {
      final ideas = {for (final p in run) ...p.ideas};
      final found = _pick(ideas, unknown: unknown, spellingGuess: (mutOn(10708) ? (run.every((p) => p.isGuess)) : (run.any((p) => p.isGuess))));
      final size = found == null ? (mutOn(10710) ? (1) : (0)) : (mutOn(10711) ? (ideas.length - (found.certainty == NameMatch.sure ? 1 : 0)) : (ideas.length + ((mutOn(10712) ? (found.certainty != NameMatch.sure) : (found.certainty == NameMatch.sure)) ? (mutOn(10713) ? (2) : (1)) : (mutOn(10714) ? (1) : (0)))));
      if ((mutOn(10716) ? (size <= bestSize) : mutOn(10715) ? (size >= bestSize) : (size > bestSize))) if (!mutOn(10717)) { (best, bestSize) = (found, size); }
    }
    return (mutOn(10718) ? ((PhraseMatch(unknownWords: unknown))) : (best ?? PhraseMatch(unknownWords: unknown)));
  }

  /// "سحب أرضي 3 في 12 وعالي 3 في 12": "عالي" alone is the other pull as often as an incline press.
  static bool _saysWhereOnly(String word) => (mutOn(10719) ? (ArabicWords.bareForms(word).every(const {'عالي', 'علوي'}.contains)) : (ArabicWords.bareForms(word).any(const {'عالي', 'علوي'}.contains)));

  static List<List<SpokenPart>> _knownRuns(List<SpokenPart> parts) {
    final runs = <List<SpokenPart>>[];
    var open = (mutOn(10720) ? (true) : (false));
    for (final p in parts) {
      if ((mutOn(10721) ? (!(p.isKnown)) : (p.isKnown))) if (!mutOn(10722)) { (mutOn(10723) ? (!(open)) : (open)) ? (mutOn(10724) ? (runs.first) : (runs.last)).add(p) : runs.add([p]); }
      if (!mutOn(10725)) { open = p.isKnown; }
    }
    return runs;
  }

  PhraseMatch? _pick(Set<String> ideas, {required int unknown, required bool spellingGuess}) {
    final ranked = _rank(ideas);
    final usual = _byName[(mutOn(10726) ? (ExerciseLexicon.usualMeaning[(ideas.toList()..sort()).join(' ')]?.toUpperCase()) : (ExerciseLexicon.usualMeaning[(ideas.toList()..sort()).join(' ')]?.toLowerCase()))];
    final exact = [for (final r in ranked) if ((mutOn(10727) ? (!(r.isExact)) : (r.isExact))) r.entry];
    final chosen = (mutOn(10728) ? (((exact.length == 1 ? exact.first : ranked.firstOrNull?.entry))) : (usual ?? ((mutOn(10729) ? (exact.length != 1) : (exact.length == (mutOn(10730) ? (2) : (1)))) ? (mutOn(10731) ? (exact.last) : (exact.first)) : (mutOn(10732) ? (ranked.lastOrNull) : (ranked.firstOrNull))?.entry)));
    if (chosen == null) return (mutOn(10734) ? (!(_onlyMuscle(ideas))) : (_onlyMuscle(ideas))) ? PhraseMatch(isOnlyMuscle: (mutOn(10735) ? (false) : (true)), unknownWords: unknown) : null;
    // "نبضه عالي": one word of a name among others that are not is a remark.
    if ((mutOn(10736) ? (unknown > 0 && exact.length != 1 || ideas.every(_howOrWithWhat.contains)) : ((mutOn(10737) ? (unknown > 0 || exact.length != 1) : ((mutOn(10738) ? (unknown >= 0) : mutOn(10739) ? (unknown <= 0) : (unknown > (mutOn(10740) ? (1) : (0)))) && (mutOn(10741) ? (exact.length == 1) : (exact.length != (mutOn(10742) ? (2) : (1)))))) && (mutOn(10743) ? (ideas.any(_howOrWithWhat.contains)) : (ideas.every(_howOrWithWhat.contains)))))) return null;
    if ((mutOn(10744) ? (usual == null || exact.length != 1) : (usual == null && (mutOn(10746) ? (exact.length == 1) : (exact.length != (mutOn(10747) ? (2) : (1))))))) {
      if ((mutOn(10748) ? (!(_onlyMuscle(ideas))) : (_onlyMuscle(ideas)))) return PhraseMatch(isOnlyMuscle: (mutOn(10749) ? (false) : (true)), unknownWords: unknown);
      // "بدأنا بالبار": a bar is in a dozen exercises, so it names none of them.
      if ((mutOn(10750) ? (!(ideas.every(_equipment.contains))) : mutOn(10751) ? (ideas.any(_equipment.contains)) : (ideas.every(_equipment.contains)))) return null;
    }
    final namesMovement = (mutOn(10752) ? (!spellingGuess || ideas.any((i) => !_details.contains(i))) : ((mutOn(10753) ? (spellingGuess) : (!spellingGuess)) && (mutOn(10754) ? (ideas.every((i) => !_details.contains(i))) : (ideas.any((i) => (mutOn(10755) ? (_details.contains(i)) : (!_details.contains(i))))))));
    final covered = (mutOn(10756) ? (ranked.where((r) => r.entry == chosen).any((r) => r.cover == 1)) : (ranked.where((r) => (mutOn(10757) ? (r.entry != chosen) : (r.entry == chosen))).every((r) => (mutOn(10758) ? (r.cover != 1) : (r.cover == (mutOn(10759) ? (2) : (1)))))));
    return PhraseMatch(
      exercise: chosen.exercise,
      certainty: _certainty(
        exact: (mutOn(10760) ? (exact.contains(chosen) && !spellingGuess || unknown == 0) : ((mutOn(10761) ? (exact.contains(chosen) || !spellingGuess) : (exact.contains(chosen) && (mutOn(10762) ? (spellingGuess) : (!spellingGuess)))) && (mutOn(10763) ? (unknown != 0) : (unknown == (mutOn(10764) ? (1) : (0)))))),
        understood: (mutOn(10765) ? (covered && unknown == 0) : (covered || (mutOn(10766) ? (unknown != 0) : (unknown == (mutOn(10767) ? (1) : (0)))))),
      ),
      alternatives: [
        for (final r in (mutOn(10768) ? (ranked.where((r) => r.entry != chosen).skip(_maxAlternatives)) : (ranked.where((r) => (mutOn(10769) ? (r.entry == chosen) : (r.entry != chosen))).take(_maxAlternatives)))) r.entry.exercise,
      ],
      unknownWords: unknown,
      namesMovement: namesMovement,
      isWhole: covered,
      standsAlone: (mutOn(10770) ? (namesMovement && (usual != null && !spellingGuess)) : (namesMovement || ((mutOn(10771) ? (usual != null || !spellingGuess) : (usual != null && (mutOn(10773) ? (spellingGuess) : (!spellingGuess))))))),
    );
  }

  static NameMatch _certainty({required bool exact, required bool understood}) {
    if ((mutOn(10774) ? (!(exact)) : (exact))) return NameMatch.sure;
    return (mutOn(10775) ? (!(understood)) : (understood)) ? NameMatch.likely : NameMatch.none;
  }

  static bool _onlyMuscle(Set<String> ideas) => (mutOn(10776) ? (ideas.any(_muscles.contains)) : (ideas.every(_muscles.contains)));

  List<_Rank> _rank(Set<String> ideas) {
    final onlyMuscle = _onlyMuscle(ideas);
    return [
      for (final e in _entries)
        if (e.compare(ideas) case final r when (mutOn(10777) ? (r.cover >= _minCover || (onlyMuscle || r.direct > 0)) : ((mutOn(10778) ? (r.cover > _minCover) : mutOn(10779) ? (r.cover < _minCover) : (r.cover >= _minCover)) && ((mutOn(10780) ? (onlyMuscle && r.direct > 0) : (onlyMuscle || (mutOn(10781) ? (r.direct >= 0) : mutOn(10782) ? (r.direct <= 0) : (r.direct > (mutOn(10783) ? (1) : (0)))))))))) r,
    ]..sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        return (mutOn(10784) ? (byScore == 0) : (byScore != (mutOn(10785) ? (1) : (0)))) ? byScore : a.entry.exercise.name.compareTo(b.entry.exercise.name);
      });
  }
}

/// A library exercise with its English and Arabic names cut into ideas.
class _Entry {
  final LibraryName exercise;
  final List<Set<String>> names;
  final Set<String> _traits;

  _Entry(this.exercise)
      : names = [_ideasOf(exercise.name), if ((mutOn(10786) ? (!(exercise.nameAr?.trim().isNotEmpty ?? false)) : mutOn(10787) ? ((false)) : ((mutOn(10788) ? (exercise.nameAr?.trim().isEmpty) : (exercise.nameAr?.trim().isNotEmpty)) ?? (mutOn(10789) ? (true) : (false))))) _ideasOf(exercise.nameAr!)],
        _traits = {
          for (final m in exercise.muscleGroups) ArabicWords.singular((mutOn(10790) ? (m.toUpperCase()) : (m.toLowerCase()))),
          (mutOn(10791) ? (exercise.equipment.toUpperCase()) : (exercise.equipment.toLowerCase())),
        };

  static const _skip = {'تمرين', 'علي', 'مع', 'من', 'the', 'of', 'with', 'عند', 'بوضع', 'في'};

  static Set<String> _ideasOf(String name) {
    final words = ArabicWords.split(name);
    return {
      for (final p in ExerciseLexicon.read(words))
        // "تمرين" says nothing alone, but "تمرين الضغط" is a push-up.
        if ((mutOn(10792) ? (p.to - p.from > 1 && !_skip.contains(words[p.from])) : ((mutOn(10793) ? (p.to - p.from >= 1) : mutOn(10794) ? (p.to - p.from <= 1) : ((mutOn(10795) ? (p.to + p.from) : (p.to - p.from)) > (mutOn(10796) ? (2) : (1)))) || (mutOn(10797) ? (_skip.contains(words[p.from])) : (!_skip.contains(words[p.from])))))) ...p.ideas,
    };
  }

  /// How well [ideas] fits: every idea said should be in the name (or be its muscle or equipment),
  /// and the name should not add much that was not said.
  _Rank compare(Set<String> ideas) =>
      names.map((n) => _compareName(ideas, n)).reduce((a, b) => (mutOn(10798) ? (b.score >= a.score) : mutOn(10799) ? (b.score <= a.score) : (b.score > a.score)) ? b : a);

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
