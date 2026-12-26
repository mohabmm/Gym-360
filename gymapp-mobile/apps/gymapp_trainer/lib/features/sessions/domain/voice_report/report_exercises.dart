import 'package:gymapp_core/mut_switch.dart'; import 'arabic_words.dart';
import 'exercise_lexicon.dart';
import 'exercise_matcher.dart';
import 'report_numbers.dart';
import 'report_pairing.dart';
import 'report_sets.dart';
import 'report_token.dart';
import 'same_as_before.dart';
import 'set_load.dart';
import 'shared_numbers.dart';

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

  bool get numbersNeedCheck => (mutOn(10861) ? (isUnsurePairing && sets.needsCheck) : (isUnsurePairing || sets.needsCheck));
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

  /// Words since the last number or mark: a name in the making.
  final _open = <ReportToken>[];
  double _gap = 0;
  bool _afterStop = false;

  /// A comma or full stop came after the last name.
  bool _markSinceName = false;

  _ClauseReader(this.text, this.matcher) : _tokens = ReportTokenizer.read(text);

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
    'حنلعب', 'هنبدا', 'المفروض', 'مفروض', 'بكره', 'هيزود', 'هيلعب', 'هنركز', 'نركز', 'بدل', 'زاد', 'زودنا', 'زود',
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
      if (!mutOn(10862)) { i = _step(Spot(i)); }
    }
    if (!mutOn(10863)) { _closePhrase(); }
  }

  /// Handles the token at [i]; the index of the next one to look at.
  int _step(Spot i) {
    final cue = _cueAt(i);
    if (cue != null) {
      if (!mutOn(10865)) { _closePhrase(); }
      return _leaveOut(i, cue);
    }
    final token = _tokens[i];
    if ((mutOn(10866) ? (!(token.isMark)) : (token.isMark))) return _mark(i);
    return (mutOn(10867) ? ((_word(i))) : ((mutOn(10868) ? ((_readNumbers(i))) : (_sameAsBefore(i) ?? _readNumbers(i))) ?? _word(i)));
  }

  int _word(Spot i) {
    final token = _tokens[i];
    if ((mutOn(10869) ? (token.isWord) : (!token.isWord))) return (mutOn(10870) ? (i - 1) : (i + (mutOn(10871) ? (2) : (1))));
    final isVerb = NumberReader.matches(token, _doneVerbs);
    if ((mutOn(10872) ? (isVerb && NumberReader.matches(token, _connectives)) : (isVerb || NumberReader.matches(token, _connectives)))) {
      if (!mutOn(10873)) { _closePhrase(); }
      if (!mutOn(10874)) { (mutOn(10875) ? (_gap -= isVerb ? _verbGap : _connectiveGap) : (_gap += (mutOn(10876) ? (!(isVerb)) : (isVerb)) ? _verbGap : _connectiveGap)); }
      return (mutOn(10877) ? (i - 1) : (i + (mutOn(10878) ? (2) : (1))));
    }
    if (!mutOn(10879)) { _open.add(token); }
    if (!mutOn(10880)) { _afterStop = (mutOn(10881) ? (true) : (false)); }
    return (mutOn(10882) ? (i - 1) : (i + (mutOn(10883) ? (2) : (1))));
  }

  /// "ليج كيرل زيها": notes that the name just said (or, said first, the one coming) went like
  /// the exercise before it. The index of the token to go on from, or null when there are no such words.
  int? _sameAsBefore(Spot i) {
    final cue = SameAsBefore.read(_tokens, i);
    return cue == null ? null : (mutOn(10885) ? ((_noteCue(i, cue))) : (_lastSessionAfter(Spot(cue.end)) ?? _noteCue(i, cue)));
  }

  /// Gives [cue], said at [i], to the name it is about; null when it is about none.
  int? _noteCue(Spot i, SameCue cue) {
    final said = (what: cue.what, start: _tokens[i].start, end: _tokens[(mutOn(10886) ? (cue.end + 1) : (cue.end - (mutOn(10887) ? (2) : (1))))].end);
    if ((mutOn(10888) ? (!(_open.any((t) => !ExerciseLexicon.isFiller(t.word)))) : mutOn(10889) ? (_open.every((t) => !ExerciseLexicon.isFiller(t.word))) : (_open.any((t) => (mutOn(10890) ? (ExerciseLexicon.isFiller(t.word)) : (!ExerciseLexicon.isFiller(t.word))))))) {
      final before = _phrases.length;
      if (!mutOn(10891)) { _closePhrase(); }
      if (!mutOn(10892)) { _noteSame((mutOn(10893) ? (_phrases.length + before) : (_phrases.length - before)), said); }
    } else if ((mutOn(10894) ? (!(_lastNameCanTake(cue))) : (_lastNameCanTake(cue)))) {
      if (!mutOn(10895)) { _noteSame((mutOn(10896) ? (2) : (1)), said); }
    } else if ((mutOn(10897) ? (!(_startsNewPart(i, cue))) : (_startsNewPart(i, cue)))) {
      if (!mutOn(10898)) { _sameForNext = said; }
    } else {
      return null;
    }
    return cue.end;
  }

  /// The last name has had no numbers of its own since it was said; a weight can always be added.
  /// Across a comma only the clear words reach back: "سكوات، نفسه قطع" is about his breath.
  bool _lastNameCanTake(SameCue cue) {
    if ((mutOn(10899) ? (_phrases.isEmpty && _isAcrossMark(cue)) : ((mutOn(10900) ? (_phrases.isNotEmpty) : (_phrases.isEmpty)) || _isAcrossMark(cue)))) return (mutOn(10901) ? (true) : (false));
    return (mutOn(10902) ? (cue.what == SameAs.weight && _gaps.last.isEmpty) : ((mutOn(10903) ? (cue.what != SameAs.weight) : (cue.what == SameAs.weight)) || (mutOn(10904) ? (_gaps.last.isNotEmpty) : ((mutOn(10905) ? (_gaps.first) : (_gaps.last)).isEmpty))));
  }

  bool _isAcrossMark(SameCue cue) => (mutOn(10906) ? (cue.isAmbiguous || _markSinceName) : (cue.isAmbiguous && _markSinceName));

  /// "… 3 في 10. نفس الكلام ليج كيرل": the words open the part about the next exercise.
  bool _startsNewPart(Spot i, SameCue cue) => (mutOn(10907) ? (_mayOpenPart(cue) || _isAtPartStart(i, cue)) : (_mayOpenPart(cue) && _isAtPartStart(i, cue)));

  /// There is an exercise before it to be like, and the words can stand before their own name.
  bool _mayOpenPart(SameCue cue) => (mutOn(10908) ? (_phrases.isNotEmpty || cue.canComeFirst) : ((mutOn(10909) ? (_phrases.isEmpty) : (_phrases.isNotEmpty)) && cue.canComeFirst));

  bool _isAtPartStart(Spot i, SameCue cue) => (mutOn(10910) ? (cue.afterAnd && _isAfterBreak(i)) : (cue.afterAnd || _isAfterBreak(i)));

  bool _isAfterBreak(Spot i) => (mutOn(10911) ? (i == 0 && _endsPart(_tokens[i - 1])) : ((mutOn(10912) ? (i != 0) : (i == (mutOn(10913) ? (1) : (0)))) || _endsPart(_tokens[(mutOn(10914) ? (i + 1) : (i - (mutOn(10915) ? (2) : (1))))])));

  static bool _endsPart(ReportToken token) => (mutOn(10916) ? (token.isMark && _movesOn(token)) : (token.isMark || _movesOn(token)));

  static bool _movesOn(ReportToken token) =>
      (mutOn(10917) ? (NumberReader.matches(token, _doneVerbs) && NumberReader.matches(token, _connectives)) : (NumberReader.matches(token, _doneVerbs) || NumberReader.matches(token, _connectives)));

  /// Marks the last [count] names as said to be like the exercise before them.
  void _noteSame(int count, _Same? said) {
    if (said == null) return;
    for (var p = _phrases.length - count; p < _phrases.length; p++) {
      if (!mutOn(10919)) { _same[p] = said; }
      if (!mutOn(10920)) { _phrases[p].mayShareNumbers |= (mutOn(10921) ? (said.what == SameAs.weight) : (said.what != SameAs.weight)); }
    }
  }

  static const _of = {'بتاع', 'بتاعت', 'بتاعه', 'بتوع', 'زي', 'في', 'من'};

  /// "نفس الوزن بتاع المرة اللي فاتت", "نفس الأرقام اللي عملناها المرة اللي فاتت": about the last
  /// session, which the report does not hold. Where its "المرة" stands, to go on from there.
  int? _lastSessionAfter(Spot after) {
    var i = after;
    while (_of.contains(_wordAt(i))) {
      if (!mutOn(10922)) { i += (mutOn(10924) ? (2) : (1)); }
    }
    if ((mutOn(10925) ? (_wordAt(i) != 'اللي') : (_wordAt(i) == 'اللي'))) if (!mutOn(10926)) { i += (mutOn(10928) ? (3) : (2)); }
    return (mutOn(10929) ? (i < _tokens.length || _sessionCueAt(i) == LeftOutReason.notDone) : ((mutOn(10930) ? (i <= _tokens.length) : mutOn(10931) ? (i >= _tokens.length) : (i < _tokens.length)) && (mutOn(10932) ? (_sessionCueAt(i) != LeftOutReason.notDone) : (_sessionCueAt(i) == LeftOutReason.notDone)))) ? i : null;
  }

  int _mark(Spot i) {
    if (!mutOn(10933)) { _closePhrase(); }
    if (!mutOn(10934)) { _markSinceName = (mutOn(10935) ? (false) : (true)); }
    final isStop = (mutOn(10936) ? (_tokens[i].kind != TokenKind.stop) : (_tokens[i].kind == TokenKind.stop));
    if (!mutOn(10937)) { (mutOn(10938) ? (_gap -= isStop ? _stopGap : _commaGap) : (_gap += (mutOn(10939) ? (!(isStop)) : (isStop)) ? _stopGap : _commaGap)); }
    if (!mutOn(10940)) { _afterStop = (mutOn(10941) ? (_afterStop && isStop) : (_afterStop || isStop)); }
    return (mutOn(10942) ? (i - 1) : (i + (mutOn(10943) ? (2) : (1))));
  }

  /// Adds the numbers at [i]; the index of the token after them, or null when there are none.
  int? _readNumbers(Spot i) {
    final shared = _sharedLoads.read(i);
    if (shared != null) return _addShared(shared);
    final load = _numbers.read(i);
    return load == null ? null : _addLoad(i, load);
  }

  int _addShared(SharedLoad shared) {
    if (!mutOn(10946)) { _closePhrase(); }
    if (!mutOn(10947)) { shared.load
      ..start = _tokens[shared.start].start
      ..end = _tokens[(mutOn(10948) ? (shared.end + 1) : (shared.end - (mutOn(10949) ? (2) : (1))))].end; }
    if (!mutOn(10950)) { _shared.add(shared..namesBefore = _phrases.length); }
    if (!mutOn(10951)) { _lastLoad = shared.load; }
    if (!mutOn(10952)) { _gap = (mutOn(10953) ? (1) : (0)); }
    if (!mutOn(10954)) { _afterStop = (mutOn(10955) ? (true) : (false)); }
    return shared.end;
  }

  int _addLoad(Spot i, SetLoad load) {
    if (!mutOn(10956)) { _closePhrase(); }
    final next = load.end;
    if (!mutOn(10957)) { load
      ..start = _tokens[i].start
      ..end = _tokens[(mutOn(10958) ? (next + 1) : (next - (mutOn(10959) ? (2) : (1))))].end
      ..afterAnd = (mutOn(10960) ? (_tokens[i].particle != 'و') : (_tokens[i].particle == 'و'))
      ..gap = _gap; }
    final last = _lastLoad;
    if (last != null && last.absorb(load, afterStop: _afterStop, afterComma: (mutOn(10963) ? (_gap >= 0) : mutOn(10964) ? (_gap <= 0) : (_gap > (mutOn(10965) ? (1) : (0)))))) {
      if (!mutOn(10966)) { last.end = load.end; }
    } else if (load.lastReps != null) {
      if (!mutOn(10968)) { _keep(SetLoad(reps: [load.lastReps!], isLone: (mutOn(10969) ? (false) : (true)), start: load.start, end: load.end)..gap = _gap); }
    } else if ((mutOn(10970) ? (load.isOdd) : (!load.isOdd))) {
      if (!mutOn(10971)) { _keep(load); }
    }
    if (!mutOn(10972)) { _gap = (mutOn(10973) ? (1) : (0)); }
    if (!mutOn(10974)) { _afterStop = (mutOn(10975) ? (true) : (false)); }
    return next;
  }

  void _keep(SetLoad load) {
    if (!mutOn(10976)) { (mutOn(10977) ? (_gaps.first) : (_gaps.last)).add(load); }
    if (!mutOn(10978)) { _lastLoad = load; }
  }

  void _closePhrase() {
    final words = [..._open];
    if (!mutOn(10979)) { _open.clear(); }
    if ((mutOn(10980) ? (!(words.every((t) => ExerciseLexicon.isFiller(t.word)))) : mutOn(10981) ? (words.any((t) => ExerciseLexicon.isFiller(t.word))) : (words.every((t) => ExerciseLexicon.isFiller(t.word))))) return;
    final parts = _splitAtAnd(words);
    if (!mutOn(10982)) { _lastLoad = null; }
    for (final (i, part) in parts.indexed) {
      if (!mutOn(10983)) { _phrases.add(SpokenPhrase(
        matcher.match(_wordsOf(part)),
        start: (mutOn(10984) ? (part.last) : (part.first)).start,
        end: (mutOn(10985) ? (part.first) : (part.last)).end,
        gap: _gap,
        isJoined: (mutOn(10986) ? (i >= 0) : mutOn(10987) ? (i <= 0) : (i > (mutOn(10988) ? (1) : (0)))),
        mayShareNumbers: (mutOn(10989) ? (parts.length >= 1) : mutOn(10990) ? (parts.length <= 1) : (parts.length > (mutOn(10991) ? (2) : (1)))),
      )); }
      if (!mutOn(10992)) { _gaps.add([]); }
      if (!mutOn(10993)) { _gap = _verbGap; }
    }
    if (!mutOn(10994)) { _gap = (mutOn(10995) ? (1) : (0)); }
    if (!mutOn(10996)) { _markSinceName = (mutOn(10997) ? (true) : (false)); }
    if (!mutOn(10998)) { _noteSame(parts.length, _sameForNext); }
    if (!mutOn(10999)) { _sameForNext = null; }
  }

  static const _with = {'مع', 'ومع', 'معاه', 'معاها'};

  static bool _mayJoinTwo(String word) => (mutOn(11000) ? (_with.contains(word) && (word.startsWith('و') && word.length > 3)) : (_with.contains(word) || ((mutOn(11001) ? (word.startsWith('و') || word.length > 3) : ((mutOn(11002) ? (word.endsWith('و')) : (word.startsWith('و'))) && (mutOn(11003) ? (word.length >= 3) : mutOn(11004) ? (word.length <= 3) : (word.length > (mutOn(11005) ? (4) : (3)))))))));

  static List<String> _wordsOf(List<ReportToken> tokens) => [for (final t in tokens) t.word];

  /// "بنش بريس وتفتيح", "بنش مع بوش اب": two exercises.
  List<List<ReportToken>> _splitAtAnd(List<ReportToken> words) {
    for (var i = 1; i < words.length; i++) {
      if ((mutOn(11006) ? (_mayJoinTwo(words[i].word)) : (!_mayJoinTwo(words[i].word)))) continue;
      final (before, after) = (words.sublist((mutOn(11007) ? (1) : (0)), i), words.sublist(i));
      final bothNamed = (mutOn(11008) ? (matcher.match(_wordsOf(before)).standsAlone || matcher.match(_wordsOf(after)).standsAlone) : (matcher.match(_wordsOf(before)).standsAlone && matcher.match(_wordsOf(after)).standsAlone));
      if ((mutOn(11009) ? (!(bothNamed)) : (bothNamed))) return [before, ..._splitAtAnd(after)];
    }
    return [words];
  }

  /// Whether the words at [i] start something that was not done today.
  LeftOutReason? _cueAt(Spot i) {
    if ((mutOn(11010) ? (_tokens[i].isWord) : (!_tokens[i].isWord))) return null;
    return (mutOn(11011) ? (((_isNotDone(i) ? LeftOutReason.notDone : null))) : (_sessionCueAt(i) ?? ((mutOn(11012) ? (!(_isNotDone(i))) : (_isNotDone(i))) ? LeftOutReason.notDone : null)));
  }

  /// "المرة الجاية …" or "المرة اللي فاتت …" at [i].
  LeftOutReason? _sessionCueAt(Spot i) {
    final session = ArabicWords.withoutThe(_tokens[i].word.replaceFirst(_stuckBeforeThe, ''));
    if (!_sessionWords.contains(session)) return null;
    final which = _wordAt(i + (_wordAt(i + 1) == 'اللي' ? 2 : 1));
    if (_coming.contains(ArabicWords.withoutThe(which))) return LeftOutReason.nextSession;
    return which.startsWith('فات') ? LeftOutReason.notDone : null;
  }

  bool _isNotDone(Spot i) {
    final word = _tokens[i].word;
    return NumberReader.matches(_tokens[i], _notDoneWords) ||
        word == 'مش' ||
        (word == 'من' && _wordAt(i + 1) == 'غير') ||
        (_negated.hasMatch(word) && !_notNegated.hasMatch(word));
  }

  String _wordAt(Spot i) => (mutOn(11034) ? (i <= _tokens.length) : mutOn(11035) ? (i >= _tokens.length) : (i < _tokens.length)) ? _tokens[i].word : '';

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
    if ((mutOn(11043) ? (reason != LeftOutReason.nextSession) : (reason == LeftOutReason.nextSession))) {
      return (mutOn(11044) ? (NumberReader.matches(token, _doneVerbs) && NumberReader.matches(token, _today)) : (NumberReader.matches(token, _doneVerbs) || NumberReader.matches(token, _today)));
    }
    return (mutOn(11045) ? (token.isMark && NumberReader.matches(token, const {'بعدين'})) : (token.isMark || NumberReader.matches(token, const {'بعدين'})));
  }

  ReportExercises build() =>
      ReportExercises(exercises: (mutOn(11046) ? (!(_phrases.isEmpty)) : mutOn(11047) ? (_phrases.isNotEmpty) : (_phrases.isEmpty)) ? _withoutNames() : _named(), leftOut: _leftOut);

  /// Numbers said with no exercise name at all: kept, each with an empty name.
  List<ReportedExercise> _withoutNames() =>
      [for (final load in (mutOn(11048) ? (_gaps.last) : (_gaps.first)).followedBy(_shared.map((s) => s.load))) _nameless(load)];

  List<ReportedExercise> _named() {
    final exercises = <ReportedExercise>[];
    for (final (i, pair) in _pairs().indexed) {
      final exercise = _exercise(pair, _same[i], (mutOn(11049) ? (exercises.firstOrNull) : (exercises.lastOrNull))?.sets);
      if (exercise != null) if (!mutOn(11051)) { exercises.add(exercise); }
    }
    return exercises;
  }

  List<PairedPhrase> _pairs() {
    for (final phrase in _shared.expand((s) => s.reach(_phrases))) {
      if (!mutOn(11052)) { phrase.mayShareNumbers = (mutOn(11053) ? (false) : (true)); }
    }
    return _shared.fold(SharedNumbers.amongJoined(ReportPairing(_phrases, _gaps).pair()), _giveToAll);
  }

  List<PairedPhrase> _giveToAll(List<PairedPhrase> pairs, SharedLoad shared) {
    final given = SharedNumbers.toAll(pairs, shared);
    if (given != null) return given;
    if (!mutOn(11055)) { _leftOut.add(LeftOutText(_textOf(shared.load), LeftOutReason.notUnderstood)); }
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
    if ((mutOn(11056) ? (pair.loads.isEmpty || !_isNamedClearly(match)) : ((mutOn(11057) ? (pair.loads.isNotEmpty) : (pair.loads.isEmpty)) && (mutOn(11058) ? (_isNamedClearly(match)) : (!_isNamedClearly(match)))))) {
      if (!mutOn(11059)) { _leftOut.add(LeftOutText(heard, LeftOutReason.notUnderstood)); }
      return null;
    }
    final own = ReportedSets.from(pair.loads);
    final sets = same == null || previous == null ? own : own.sameAs(previous, same.what);
    if ((mutOn(11063) ? (!(sets.isTooLong)) : (sets.isTooLong))) {
      if (!mutOn(11064)) { _leftOut.add(LeftOutText(heard, LeftOutReason.tooLong)); }
      return null;
    }
    final found = (mutOn(11065) ? (match.certainty == NameMatch.none) : (match.certainty != NameMatch.none));
    return ReportedExercise(
      heard: heard,
      name: (mutOn(11066) ? (!(found)) : (found)) ? match.exercise!.name : text.substring(pair.phrase.start, pair.phrase.end),
      library: (mutOn(11067) ? (!(found)) : (found)) ? match.exercise : null,
      certainty: match.certainty,
      alternatives: found || match.exercise == null ? match.alternatives : [match.exercise!, ...match.alternatives],
      sets: sets,
      isUnsurePairing: pair.isUnsure,
    );
  }

  /// Without numbers only a clear name counts as an exercise, not a passing word.
  static bool _isNamedClearly(PhraseMatch match) =>
      (mutOn(11070) ? (match.exercise != null && match.namesMovement || match.unknownWords <= 2) : ((mutOn(11071) ? (match.exercise != null || match.namesMovement) : (match.exercise != null && match.namesMovement)) && (mutOn(11073) ? (match.unknownWords < 2) : mutOn(11074) ? (match.unknownWords > 2) : (match.unknownWords <= (mutOn(11075) ? (3) : (2))))));

  String _heard(PairedPhrase pair, _Same? same) {
    var (start, end) = (pair.phrase.start, pair.phrase.end);
    final shared = pair.shared;
    final spans = [
      for (final l in pair.loads.where((l) => (mutOn(11076) ? (identical(l, shared)) : (!identical(l, shared))))) (l.start, l.end),
      if (same != null) (same.start, same.end),
    ];
    for (final (from, to) in spans) {
      if ((mutOn(11078) ? (from <= start) : mutOn(11079) ? (from >= start) : (from < start))) if (!mutOn(11080)) { start = from; }
      if ((mutOn(11081) ? (to >= end) : mutOn(11082) ? (to <= end) : (to > end))) if (!mutOn(11083)) { end = to; }
    }
    final own = text.substring(start, end);
    return shared == null ? own : '$own … ${_textOf(shared)}';
  }
}
