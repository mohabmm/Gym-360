import 'arabic_words.dart';
import 'exercise_lexicon.dart';
import 'exercise_matcher.dart';
import 'report_numbers.dart';
import 'report_pairing.dart';
import 'report_sets.dart';
import 'report_token.dart';
import 'same_as_before.dart';
import 'set_load.dart';
import 'shared_numbers.dart';
import 'spoken_shorthand.dart';

/// One exercise read from the coach's report, for the coach to review.
class ReportedExercise {
  /// The coach's own words this came from.
  final String heard;

  /// The library's name, or the words as said when it is not in the library. Empty when no name was said.
  final String name;
  final LibraryName? library;
  final NameMatch certainty;
  final List<LibraryName> alternatives;
  final ReportedSets sets;

  /// The numbers could belong to the exercise next to it.
  final bool isUnsurePairing;

  const ReportedExercise({
    required this.heard,
    required this.name,
    required this.certainty,
    required this.sets,
    this.library,
    this.alternatives = const [],
    this.isUnsurePairing = false,
  });

  bool get numbersNeedCheck => isUnsurePairing || sets.needsCheck;
}

/// Why a part of the report was not turned into an exercise.
enum LeftOutReason {
  /// About the next session ("المرة الجاية …").
  nextSession,

  /// Not done, or a plan ("معملناش …", "محتاج …").
  notDone,

  /// Longer than the app keeps for one exercise.
  tooLong,

  /// Just talk, or not understood.
  notUnderstood,
}

class LeftOutText {
  final String text;
  final LeftOutReason reason;

  const LeftOutText(this.text, this.reason);
}

/// Everything read from a report: nothing of it is saved until the coach confirms.
class ReportExercises {
  final List<ReportedExercise> exercises;
  final List<LeftOutText> leftOut;

  const ReportExercises({this.exercises = const [], this.leftOut = const []});

  /// Reads [report] against the gym's own exercise library.
  factory ReportExercises.read(String report, ExerciseMatcher matcher) {
    final clauses = _ClauseReader(report, matcher)..read();
    return clauses.build();
  }
}

/// Words that say an exercise went like the one before it, with where they stand in the text.
typedef _Same = ({SameAs what, int start, int end});

/// Goes over the report once, cutting it into names, numbers and parts to leave out.
class _ClauseReader {
  final String text;
  final ExerciseMatcher matcher;
  final List<ReportToken> _tokens;
  late final NumberReader _numbers = NumberReader(_tokens);
  late final SharedLoadReader _sharedLoads = SharedLoadReader(_tokens, _numbers);

  final _phrases = <SpokenPhrase>[];
  final _gaps = <List<SetLoad>>[[]];
  final _shared = <SharedLoad>[];
  final _leftOut = <LeftOutText>[];

  /// The names (by their place in [_phrases]) the coach said went like the exercise before them.
  final _same = <int, _Same>{};

  /// "ونفس الكلام ليج كيرل": said before its name, so it waits for the next one.
  _Same? _sameForNext;

  /// The numbers the coach may still be adding to.
  SetLoad? _lastLoad;

  /// Plates or a pin were said before the sets they are for: "طارة 20 كل ناحية 3 في 12".
  bool _checkNext = false;

  /// Words since the last number or mark: a name in the making.
  final _open = <ReportToken>[];
  double _gap = 0;
  bool _afterStop = false;

  /// A comma or full stop came after the last name.
  bool _markSinceName = false;

  _ClauseReader(this.text, this.matcher) : _tokens = SpokenShorthand.spellOut(ReportTokenizer.read(text));

  static const _connectives = {
    'بعدين', 'بعدها', 'ثم', 'بعده', 'بعد', 'كده', 'كمان', 'اخيرا', //
  };
  static const _doneVerbs = {
    'لعبنا', 'عملنا', 'خدنا', 'بدانا', 'كملنا', 'خلصنا', 'ختمنا', 'دخلنا', 'طلعنا', 'نزلنا', 'لعب', 'عمل', 'خد', //
    'بدا', 'كمل', 'لعبت', 'عملت', 'خلص', 'شلنا', 'شال',
  };
  static const _today = {'النهارده', 'انهارده', 'اليوم'};
  static const _sessionWords = {'مره', 'حصه', 'تمرينه', 'سيشن', 'اسبوع'};
  static const _coming = {'جايه', 'جاي', 'قادمه', 'قادم', 'جيه', 'جاييه'};
  static const _notDoneWords = {
    'نزود', 'هنزود', 'حنزود', 'يزود', 'تزود', 'محتاج', 'محتاجين', 'لازم', 'عايز', 'عايزين', 'هنلعب', 'هنعمل', //
    'حنلعب', 'هنبدا', 'المفروض', 'مفروض', 'بكره', 'هيزود', 'هيلعب', 'هنركز', 'نركز', 'بدل', 'زاد', 'زودنا', 'زود', //
    'زودناها', 'زودناه', 'زودت', 'زودتها', 'زودتله',
  };
  static final _negated = RegExp(r'^(و|ف)?(ما|م)..+ش$');
  static final _notNegated = RegExp(r'^(و|ف)?(معلش|مش)');
  static final _stuckBeforeThe = RegExp(r'^[وبلف](?=ال)');

  static const _commaGap = 0.5;
  static const _stopGap = 1.0;
  static const _connectiveGap = 1.2;
  static const _verbGap = 0.6;

  void read() {
    for (var i = 0; i < _tokens.length;) {
      i = _step(Spot(i));
    }
    _closePhrase();
  }

  /// Handles the token at [i]; the index of the next one to look at.
  int _step(Spot i) {
    final cue = _cueAt(i);
    if (cue != null) {
      _closePhrase();
      return _leaveOut(i, cue);
    }
    final token = _tokens[i];
    if (token.isMark) return _mark(i);
    return _sameAsBefore(i) ?? _readNumbers(i) ?? _word(i);
  }

  static const _ownBody = {'الجسم', 'جسمه', 'جسمها'};

  /// "عقلة 3 في 8 بوزن الجسم": said after the numbers it adds nothing, and names no exercise.
  bool _isOwnBodyWeight(Spot i) =>
      _open.isEmpty && _gaps.last.isNotEmpty && _wordAt(i).endsWith('وزن') && _ownBody.contains(_wordAt(i + 1));

  /// "وزن جسمه 80": what the member weighs, not what they lifted.
  int _afterBodyWeight(Spot i) {
    final kilos = _numbers.weightAt(i);
    if (kilos == null || !kilos.isOnlyWeight) return i;
    _lastLoad?.check = true;
    return kilos.end;
  }

  int _word(Spot i) {
    final token = _tokens[i];
    if (!token.isWord) return i + 1;
    if (_isOwnBodyWeight(i)) return _afterBodyWeight(i + 2);
    final isVerb = NumberReader.matches(token, _doneVerbs);
    if (isVerb || NumberReader.matches(token, _connectives)) {
      _closePhrase();
      _gap += isVerb ? _verbGap : _connectiveGap;
      return i + 1;
    }
    _open.add(token);
    _afterStop = false;
    return i + 1;
  }

  /// "ليج كيرل زيها": notes that the name just said (or, said first, the one coming) went like
  /// the exercise before it. The index of the token to go on from, or null when there are no such words.
  int? _sameAsBefore(Spot i) {
    final cue = SameAsBefore.read(_tokens, i);
    return cue == null ? null : _lastSessionAfter(Spot(cue.end)) ?? _noteCue(i, cue);
  }

  /// Gives [cue], said at [i], to the name it is about; null when it is about none.
  int? _noteCue(Spot i, SameCue cue) {
    final said = (what: cue.what, start: _tokens[i].start, end: _tokens[cue.end - 1].end);
    if (_open.any((t) => !ExerciseLexicon.isFiller(t.word))) {
      final before = _phrases.length;
      _closePhrase();
      _noteSame(_phrases.length - before, said);
    } else if (_lastNameCanTake(cue)) {
      _noteSame(1, said);
    } else if (_startsNewPart(i, cue)) {
      _sameForNext = said;
    } else {
      return null;
    }
    return cue.end;
  }

  /// The last name has had no numbers of its own since it was said; a weight can always be added.
  /// Across a comma only the clear words reach back: "سكوات، نفسه قطع" is about his breath.
  bool _lastNameCanTake(SameCue cue) {
    if (_phrases.isEmpty || _isAcrossMark(cue)) return false;
    return cue.what == SameAs.weight || _gaps.last.isEmpty;
  }

  bool _isAcrossMark(SameCue cue) => cue.isAmbiguous && _markSinceName;

  /// "… 3 في 10. نفس الكلام ليج كيرل": the words open the part about the next exercise.
  bool _startsNewPart(Spot i, SameCue cue) => _mayOpenPart(cue) && _isAtPartStart(i, cue);

  /// There is an exercise before it to be like, and the words can stand before their own name.
  bool _mayOpenPart(SameCue cue) => _phrases.isNotEmpty && cue.canComeFirst;

  bool _isAtPartStart(Spot i, SameCue cue) => cue.afterAnd || _isAfterBreak(i);

  bool _isAfterBreak(Spot i) => i == 0 || _endsPart(_tokens[i - 1]);

  static bool _endsPart(ReportToken token) => token.isMark || _movesOn(token);

  static bool _movesOn(ReportToken token) =>
      NumberReader.matches(token, _doneVerbs) || NumberReader.matches(token, _connectives);

  /// Marks the last [count] names as said to be like the exercise before them.
  void _noteSame(int count, _Same? said) {
    if (said == null) return;
    for (var p = _phrases.length - count; p < _phrases.length; p++) {
      _same[p] = said;
      _phrases[p].mayShareNumbers |= said.what != SameAs.weight;
    }
  }

  static const _of = {'بتاع', 'بتاعت', 'بتاعه', 'بتوع', 'زي', 'في', 'من'};

  /// "نفس الوزن بتاع المرة اللي فاتت", "نفس الأرقام اللي عملناها المرة اللي فاتت": about the last
  /// session, which the report does not hold. Where its "المرة" stands, to go on from there.
  int? _lastSessionAfter(Spot after) {
    var i = after;
    while (_of.contains(_wordAt(i))) {
      i += 1;
    }
    if (_wordAt(i) == 'اللي') i += 2;
    return i < _tokens.length && _sessionCueAt(i) == LeftOutReason.notDone ? i : null;
  }

  int _mark(Spot i) {
    _closePhrase();
    _markSinceName = true;
    final isStop = _tokens[i].kind == TokenKind.stop;
    _gap += isStop ? _stopGap : _commaGap;
    _afterStop = _afterStop || isStop;
    return i + 1;
  }

  /// Adds the numbers at [i]; the index of the token after them, or null when there are none.
  int? _readNumbers(Spot i) {
    final shared = _sharedLoads.read(i);
    if (shared != null) return _addShared(shared);
    final load = _numbers.read(i) ?? _weightWasAt(i);
    return load == null ? null : _addLoad(i, load);
  }

  /// "بنش 3 في 10 والوزن كان 60 كيلو". Said before any sets it may be the trainee's own weight.
  SetLoad? _weightWasAt(Spot i) {
    final last = _lastLoad;
    final isAboutSets = _open.isEmpty && last != null && last.weights == null;
    if (!isAboutSets || !const {'الوزن', 'والوزن'}.contains(_wordAt(i))) return null;
    final load = _numbers.weightAt(_wordAt(i + 1) == 'كان' ? i + 2 : i + 1);
    return load != null && load.isOnlyWeight ? (load..check = true) : null;
  }

  int _addShared(SharedLoad shared) {
    _closePhrase();
    shared.load
      ..start = _tokens[shared.start].start
      ..end = _tokens[shared.end - 1].end;
    _shared.add(shared..namesBefore = _phrases.length);
    _lastLoad = shared.load;
    _gap = 0;
    _afterStop = false;
    return shared.end;
  }

  int _addLoad(Spot i, SetLoad load) {
    _closePhrase();
    final next = Spot(load.end);
    _describe(load, i);
    final last = _opensNextExercise(load, next) ? null : _lastLoad;
    if (last != null && last.absorb(load, afterStop: _afterStop, afterComma: _gap > 0)) {
      last.end = load.end;
    } else if (load.isLastSet) {
      _keep(_loneSet(load));
    } else if (!load.isOdd) {
      _keep(load..check |= _checkNext);
      _checkNext = false;
    } else {
      _checkNext |= load.check;
    }
    _gap = 0;
    _afterStop = false;
    return next;
  }

  /// Where [load], read at [i], stands in the text and how it was said there.
  void _describe(SetLoad load, Spot i) {
    final next = load.end;
    load
      ..start = _tokens[i].start
      ..end = _tokens[next - 1].end
      ..afterAnd = _tokens[i].particle == 'و' || (i > 0 && _tokens[i - 1].word == 'و')
      ..isWeighted = load.weights != null || (_numbers.read(Spot(next))?.isOnlyWeight ?? false)
      ..isWholeClause = _numbers.endsWithReps(Spot(next)) && (next == _tokens.length || _tokens[next].isMark)
      ..gap = _gap;
  }

  /// "آخر مجموعة 8" with no sets before it for that to be the last of.
  SetLoad _loneSet(SetLoad last) => SetLoad(
        reps: last.lastReps == null ? null : [last.lastReps!],
        weights: last.lastWeight == null ? null : [last.lastWeight!],
        isLone: true,
        start: last.start,
        end: last.end,
      )..gap = _gap;

  /// "3 مجموعات بنش 10 عدات، 4 مجموعات سكوات 8 عدات": the sets are said before each name, so the
  /// "4 مجموعات" are not the bench's.
  bool _opensNextExercise(SetLoad load, Spot after) {
    final beforeName = _gaps.length > 1 ? _gaps[_gaps.length - 2].lastOrNull : null;
    final isBeforeName = load.isOnlySets && _gap > 0 && after < _tokens.length && _tokens[after].isWord;
    return isBeforeName && (beforeName?.isOnlySets ?? false);
  }

  void _keep(SetLoad load) {
    _gaps.last.add(load);
    _lastLoad = load;
  }

  void _closePhrase() {
    final words = [..._open];
    _open.clear();
    if (words.every((t) => ExerciseLexicon.isFiller(t.word))) return;
    final parts = _splitNames(words);
    _lastLoad = null;
    for (final (i, part) in parts.indexed) {
      _phrases.add(SpokenPhrase(
        matcher.match(_wordsOf(part)),
        start: part.first.start,
        end: part.last.end,
        gap: _gap,
        isJoined: i > 0,
        mayShareNumbers: parts.length > 1,
      ));
      _gaps.add([]);
      _gap = _verbGap;
    }
    _gap = 0;
    _markSinceName = false;
    _noteSame(parts.length, _sameForNext);
    _sameForNext = null;
  }

  static const _with = {'مع', 'ومع', 'معاه', 'معاها'};

  static bool _mayJoinTwo(String word) => _with.contains(word) || (word.startsWith('و') && word.length > 3);

  static List<String> _wordsOf(List<ReportToken> tokens) => [for (final t in tokens) t.word];

  /// "بنش بريس وتفتيح", "بنش مع بوش اب": two exercises. So is "سكوات ليج بريس", which no one name covers.
  List<List<ReportToken>> _splitNames(List<ReportToken> words) {
    final isOneName = matcher.match(_wordsOf(words)).isWhole;
    for (var i = 1; i < words.length; i++) {
      final (before, after) = (matcher.match(_wordsOf(words.sublist(0, i))), matcher.match(_wordsOf(words.sublist(i))));
      final bothNamed = before.standsAlone && after.standsAlone;
      final areTwo = _mayJoinTwo(words[i].word) || (!isOneName && before.isWhole && after.isWhole);
      if (bothNamed && areTwo) return [words.sublist(0, i), ..._splitNames(words.sublist(i))];
    }
    return [words];
  }

  /// Whether the words at [i] start something that was not done today.
  LeftOutReason? _cueAt(Spot i) {
    if (!_tokens[i].isWord) return null;
    return _sessionCueAt(i) ?? (_isNotDone(i) ? LeftOutReason.notDone : null);
  }

  /// "المرة الجاية …" or "المرة اللي فاتت …" at [i].
  LeftOutReason? _sessionCueAt(Spot i) {
    final session = ArabicWords.withoutThe(_tokens[i].word.replaceFirst(_stuckBeforeThe, ''));
    if (_wordAt(i).contains('ال') && _coming.contains(session)) return LeftOutReason.nextSession;
    if (!_sessionWords.contains(session)) return null;
    final which = _wordAt(i + (_wordAt(i + 1) == 'اللي' ? 2 : 1));
    if (_coming.contains(ArabicWords.withoutThe(which))) return LeftOutReason.nextSession;
    return which.startsWith('فات') ? LeftOutReason.notDone : null;
  }

  static const _movedTo = {'وصلنا', 'وصلناها', 'وصل', 'وصلت', 'نزلنا', 'نزلناها', 'نزل', 'نزلت'};

  /// "سكوات 3 في 10 ب 60 وصلنا ل 70": which sets had the other weight was not said. In "سكوات وصلنا
  /// لمية كيلو 3 في 5" there are no other numbers, so these are the ones.
  bool _isWeightMovedTo(Spot i) =>
      _open.isEmpty && _lastLoad != null && NumberReader.matches(_tokens[i], _movedTo) && _isTo(i + 1);

  bool _isTo(Spot i) => const {'ل', 'لحد', 'لغايه', 'الي'}.contains(_wordAt(i)) || _particleAt(i) == 'ل';

  String _particleAt(Spot i) => i < _tokens.length ? _tokens[i].particle : '';

  bool _isNotDone(Spot i) {
    final word = _tokens[i].word;
    return _isWeightMovedTo(i) ||
        NumberReader.matches(_tokens[i], _notDoneWords) ||
        word == 'مش' ||
        (word == 'من' && _wordAt(i + 1) == 'غير') ||
        (_negated.hasMatch(word) && !_notNegated.hasMatch(word));
  }

  String _wordAt(Spot i) => i < _tokens.length ? _tokens[i].word : '';

  /// Leaves out from [i] to where the coach is back to what was done; that token's index.
  int _leaveOut(Spot i, LeftOutReason cue) {
    var reason = cue;
    var end = _tokens[i].end;
    var j = i + 1;
    for (; j < _tokens.length && !_isBack(j, reason); j++) {
      if (_cueAt(j) == LeftOutReason.nextSession) reason = LeftOutReason.nextSession;
      if (!_tokens[j].isMark) end = _tokens[j].end;
    }
    _leftOut.add(LeftOutText(text.substring(_tokens[i].start, end), reason));
    return j;
  }

  /// A plan for next time lasts until "النهارده" or a "we did"; anything else until the next mark.
  bool _isBack(Spot i, LeftOutReason reason) {
    final token = _tokens[i];
    if (reason == LeftOutReason.nextSession) {
      return NumberReader.matches(token, _doneVerbs) || NumberReader.matches(token, _today);
    }
    return token.isMark || NumberReader.matches(token, const {'بعدين'});
  }

  ReportExercises build() =>
      ReportExercises(exercises: _phrases.isEmpty ? _withoutNames() : _named(), leftOut: _leftOut);

  /// Numbers said with no exercise name at all: kept, each with an empty name.
  List<ReportedExercise> _withoutNames() =>
      [for (final load in _gaps.first.followedBy(_shared.map((s) => s.load))) _nameless(load)];

  List<ReportedExercise> _named() {
    final exercises = <ReportedExercise>[];
    for (final (i, pair) in _pairs().indexed) {
      final exercise = _exercise(pair, _same[i], exercises.lastOrNull?.sets);
      if (exercise != null) exercises.add(exercise);
    }
    return exercises;
  }

  List<PairedPhrase> _pairs() {
    for (final phrase in _shared.expand((s) => s.reach(_phrases))) {
      phrase.mayShareNumbers = true;
    }
    return _shared.fold(SharedNumbers.amongJoined(ReportPairing(_phrases, _gaps).pair()), _giveToAll);
  }

  List<PairedPhrase> _giveToAll(List<PairedPhrase> pairs, SharedLoad shared) {
    final given = SharedNumbers.toAll(pairs, shared);
    if (given != null) return given;
    _leftOut.add(LeftOutText(_textOf(shared.load), LeftOutReason.notUnderstood));
    return pairs;
  }

  String _textOf(SetLoad load) => text.substring(load.start, load.end);

  ReportedExercise _nameless(SetLoad load) => ReportedExercise(
        heard: _textOf(load),
        name: '',
        certainty: NameMatch.none,
        sets: ReportedSets.from([load]),
      );

  /// The exercise [pair] stands for; null when it is only talk, which then goes to the left-out list.
  /// With [same], what the coach did not say for it comes from [previous], the exercise before it.
  ReportedExercise? _exercise(PairedPhrase pair, _Same? same, ReportedSets? previous) {
    final match = pair.phrase.match;
    final heard = _heard(pair, same);
    if (pair.loads.isEmpty && !_isNamedClearly(match)) {
      _leftOut.add(LeftOutText(heard, LeftOutReason.notUnderstood));
      return null;
    }
    final own = ReportedSets.from(pair.loads);
    final sets = same == null || previous == null ? own : own.sameAs(previous, same.what);
    if (sets.isTooLong) {
      _leftOut.add(LeftOutText(heard, LeftOutReason.tooLong));
      return null;
    }
    final found = match.certainty != NameMatch.none;
    return ReportedExercise(
      heard: heard,
      name: found ? match.exercise!.name : text.substring(pair.phrase.start, pair.phrase.end),
      library: found ? match.exercise : null,
      certainty: match.certainty,
      alternatives: found || match.exercise == null ? match.alternatives : [match.exercise!, ...match.alternatives],
      sets: sets,
      isUnsurePairing: pair.isUnsure,
    );
  }

  /// Without numbers only a clear name counts as an exercise, not a passing word.
  static bool _isNamedClearly(PhraseMatch match) =>
      match.exercise != null && match.namesMovement && match.unknownWords <= 2;

  String _heard(PairedPhrase pair, _Same? same) {
    var (start, end) = (pair.phrase.start, pair.phrase.end);
    final shared = pair.shared;
    final spans = [
      for (final l in pair.loads.where((l) => !identical(l, shared))) (l.start, l.end),
      if (same != null) (same.start, same.end),
    ];
    for (final (from, to) in spans) {
      if (from < start) start = from;
      if (to > end) end = to;
    }
    final own = text.substring(start, end);
    return shared == null ? own : '$own … ${_textOf(shared)}';
  }
}
