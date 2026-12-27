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

  bool get numbersNeedCheck => (mutOn(10766) ? (isUnsurePairing && sets.needsCheck) : (isUnsurePairing || sets.needsCheck));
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
      if (!mutOn(10767)) { i = _step(Spot(i)); }
    }
    if (!mutOn(10768)) { _closePhrase(); }
  }

  /// Handles the token at [i]; the index of the next one to look at.
  int _step(Spot i) {
    final cue = _cueAt(i);
    if (cue != null) {
      if (!mutOn(10770)) { _closePhrase(); }
      return _leaveOut(i, cue);
    }
    final token = _tokens[i];
    if ((mutOn(10771) ? (!(token.isMark)) : (token.isMark))) return _mark(i);
    return (mutOn(10772) ? ((_word(i))) : ((mutOn(10773) ? ((_readNumbers(i))) : (_sameAsBefore(i) ?? _readNumbers(i))) ?? _word(i)));
  }

  static const _ownBody = {'الجسم', 'جسمه', 'جسمها'};

  /// "عقلة 3 في 8 بوزن الجسم": said after the numbers it adds nothing, and names no exercise.
  bool _isOwnBodyWeight(Spot i) =>
      _open.isEmpty && _gaps.last.isNotEmpty && _wordAt(i).endsWith('وزن') && _ownBody.contains(_wordAt(i + 1));

  int _word(Spot i) {
    final token = _tokens[i];
    if ((mutOn(10783) ? (token.isWord) : (!token.isWord))) return (mutOn(10784) ? (i - 1) : (i + (mutOn(10785) ? (2) : (1))));
    if ((mutOn(10786) ? (!(_isOwnBodyWeight(i))) : (_isOwnBodyWeight(i)))) return (mutOn(10787) ? (i - 2) : (i + (mutOn(10788) ? (3) : (2))));
    final isVerb = NumberReader.matches(token, _doneVerbs);
    if ((mutOn(10789) ? (isVerb && NumberReader.matches(token, _connectives)) : (isVerb || NumberReader.matches(token, _connectives)))) {
      if (!mutOn(10790)) { _closePhrase(); }
      if (!mutOn(10791)) { (mutOn(10792) ? (_gap -= isVerb ? _verbGap : _connectiveGap) : (_gap += (mutOn(10793) ? (!(isVerb)) : (isVerb)) ? _verbGap : _connectiveGap)); }
      return (mutOn(10794) ? (i - 1) : (i + (mutOn(10795) ? (2) : (1))));
    }
    if (!mutOn(10796)) { _open.add(token); }
    if (!mutOn(10797)) { _afterStop = (mutOn(10798) ? (true) : (false)); }
    return (mutOn(10799) ? (i - 1) : (i + (mutOn(10800) ? (2) : (1))));
  }

  /// "ليج كيرل زيها": notes that the name just said (or, said first, the one coming) went like
  /// the exercise before it. The index of the token to go on from, or null when there are no such words.
  int? _sameAsBefore(Spot i) {
    final cue = SameAsBefore.read(_tokens, i);
    return cue == null ? null : (mutOn(10802) ? ((_noteCue(i, cue))) : (_lastSessionAfter(Spot(cue.end)) ?? _noteCue(i, cue)));
  }

  /// Gives [cue], said at [i], to the name it is about; null when it is about none.
  int? _noteCue(Spot i, SameCue cue) {
    final said = (what: cue.what, start: _tokens[i].start, end: _tokens[(mutOn(10803) ? (cue.end + 1) : (cue.end - (mutOn(10804) ? (2) : (1))))].end);
    if ((mutOn(10805) ? (!(_open.any((t) => !ExerciseLexicon.isFiller(t.word)))) : mutOn(10806) ? (_open.every((t) => !ExerciseLexicon.isFiller(t.word))) : (_open.any((t) => (mutOn(10807) ? (ExerciseLexicon.isFiller(t.word)) : (!ExerciseLexicon.isFiller(t.word))))))) {
      final before = _phrases.length;
      if (!mutOn(10808)) { _closePhrase(); }
      if (!mutOn(10809)) { _noteSame((mutOn(10810) ? (_phrases.length + before) : (_phrases.length - before)), said); }
    } else if ((mutOn(10811) ? (!(_lastNameCanTake(cue))) : (_lastNameCanTake(cue)))) {
      if (!mutOn(10812)) { _noteSame((mutOn(10813) ? (2) : (1)), said); }
    } else if ((mutOn(10814) ? (!(_startsNewPart(i, cue))) : (_startsNewPart(i, cue)))) {
      if (!mutOn(10815)) { _sameForNext = said; }
    } else {
      return null;
    }
    return cue.end;
  }

  /// The last name has had no numbers of its own since it was said; a weight can always be added.
  /// Across a comma only the clear words reach back: "سكوات، نفسه قطع" is about his breath.
  bool _lastNameCanTake(SameCue cue) {
    if ((mutOn(10816) ? (_phrases.isEmpty && _isAcrossMark(cue)) : ((mutOn(10817) ? (_phrases.isNotEmpty) : (_phrases.isEmpty)) || _isAcrossMark(cue)))) return (mutOn(10818) ? (true) : (false));
    return (mutOn(10819) ? (cue.what == SameAs.weight && _gaps.last.isEmpty) : ((mutOn(10820) ? (cue.what != SameAs.weight) : (cue.what == SameAs.weight)) || (mutOn(10821) ? (_gaps.last.isNotEmpty) : ((mutOn(10822) ? (_gaps.first) : (_gaps.last)).isEmpty))));
  }

  bool _isAcrossMark(SameCue cue) => (mutOn(10823) ? (cue.isAmbiguous || _markSinceName) : (cue.isAmbiguous && _markSinceName));

  /// "… 3 في 10. نفس الكلام ليج كيرل": the words open the part about the next exercise.
  bool _startsNewPart(Spot i, SameCue cue) => (mutOn(10824) ? (_mayOpenPart(cue) || _isAtPartStart(i, cue)) : (_mayOpenPart(cue) && _isAtPartStart(i, cue)));

  /// There is an exercise before it to be like, and the words can stand before their own name.
  bool _mayOpenPart(SameCue cue) => (mutOn(10825) ? (_phrases.isNotEmpty || cue.canComeFirst) : ((mutOn(10826) ? (_phrases.isEmpty) : (_phrases.isNotEmpty)) && cue.canComeFirst));

  bool _isAtPartStart(Spot i, SameCue cue) => (mutOn(10827) ? (cue.afterAnd && _isAfterBreak(i)) : (cue.afterAnd || _isAfterBreak(i)));

  bool _isAfterBreak(Spot i) => (mutOn(10828) ? (i == 0 && _endsPart(_tokens[i - 1])) : ((mutOn(10829) ? (i != 0) : (i == (mutOn(10830) ? (1) : (0)))) || _endsPart(_tokens[(mutOn(10831) ? (i + 1) : (i - (mutOn(10832) ? (2) : (1))))])));

  static bool _endsPart(ReportToken token) => (mutOn(10833) ? (token.isMark && _movesOn(token)) : (token.isMark || _movesOn(token)));

  static bool _movesOn(ReportToken token) =>
      (mutOn(10834) ? (NumberReader.matches(token, _doneVerbs) && NumberReader.matches(token, _connectives)) : (NumberReader.matches(token, _doneVerbs) || NumberReader.matches(token, _connectives)));

  /// Marks the last [count] names as said to be like the exercise before them.
  void _noteSame(int count, _Same? said) {
    if (said == null) return;
    for (var p = _phrases.length - count; p < _phrases.length; p++) {
      if (!mutOn(10836)) { _same[p] = said; }
      if (!mutOn(10837)) { _phrases[p].mayShareNumbers |= (mutOn(10838) ? (said.what == SameAs.weight) : (said.what != SameAs.weight)); }
    }
  }

  static const _of = {'بتاع', 'بتاعت', 'بتاعه', 'بتوع', 'زي', 'في', 'من'};

  /// "نفس الوزن بتاع المرة اللي فاتت", "نفس الأرقام اللي عملناها المرة اللي فاتت": about the last
  /// session, which the report does not hold. Where its "المرة" stands, to go on from there.
  int? _lastSessionAfter(Spot after) {
    var i = after;
    while (_of.contains(_wordAt(i))) {
      if (!mutOn(10839)) { i += (mutOn(10841) ? (2) : (1)); }
    }
    if ((mutOn(10842) ? (_wordAt(i) != 'اللي') : (_wordAt(i) == 'اللي'))) if (!mutOn(10843)) { i += (mutOn(10845) ? (3) : (2)); }
    return (mutOn(10846) ? (i < _tokens.length || _sessionCueAt(i) == LeftOutReason.notDone) : ((mutOn(10847) ? (i <= _tokens.length) : mutOn(10848) ? (i >= _tokens.length) : (i < _tokens.length)) && (mutOn(10849) ? (_sessionCueAt(i) != LeftOutReason.notDone) : (_sessionCueAt(i) == LeftOutReason.notDone)))) ? i : null;
  }

  int _mark(Spot i) {
    if (!mutOn(10850)) { _closePhrase(); }
    if (!mutOn(10851)) { _markSinceName = (mutOn(10852) ? (false) : (true)); }
    final isStop = (mutOn(10853) ? (_tokens[i].kind != TokenKind.stop) : (_tokens[i].kind == TokenKind.stop));
    if (!mutOn(10854)) { (mutOn(10855) ? (_gap -= isStop ? _stopGap : _commaGap) : (_gap += (mutOn(10856) ? (!(isStop)) : (isStop)) ? _stopGap : _commaGap)); }
    if (!mutOn(10857)) { _afterStop = (mutOn(10858) ? (_afterStop && isStop) : (_afterStop || isStop)); }
    return (mutOn(10859) ? (i - 1) : (i + (mutOn(10860) ? (2) : (1))));
  }

  /// Adds the numbers at [i]; the index of the token after them, or null when there are none.
  int? _readNumbers(Spot i) {
    final shared = _sharedLoads.read(i);
    if (shared != null) return _addShared(shared);
    final load = (mutOn(10862) ? ((_weightWasAt(i))) : (_numbers.read(i) ?? _weightWasAt(i)));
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
    if (!mutOn(10882)) { _closePhrase(); }
    if (!mutOn(10883)) { shared.load
      ..start = _tokens[shared.start].start
      ..end = _tokens[(mutOn(10884) ? (shared.end + 1) : (shared.end - (mutOn(10885) ? (2) : (1))))].end; }
    if (!mutOn(10886)) { _shared.add(shared..namesBefore = _phrases.length); }
    if (!mutOn(10887)) { _lastLoad = shared.load; }
    if (!mutOn(10888)) { _gap = (mutOn(10889) ? (1) : (0)); }
    if (!mutOn(10890)) { _afterStop = (mutOn(10891) ? (true) : (false)); }
    return shared.end;
  }

  int _addLoad(Spot i, SetLoad load) {
    if (!mutOn(10892)) { _closePhrase(); }
    final next = Spot(load.end);
    if (!mutOn(10893)) { _describe(load, i); }
    final last = (mutOn(10894) ? (!(_opensNextExercise(load, next))) : (_opensNextExercise(load, next))) ? null : _lastLoad;
    if (last != null && last.absorb(load, afterStop: _afterStop, afterComma: (mutOn(10897) ? (_gap >= 0) : mutOn(10898) ? (_gap <= 0) : (_gap > (mutOn(10899) ? (1) : (0)))))) {
      if (!mutOn(10900)) { last.end = load.end; }
    } else if ((mutOn(10901) ? (!(load.isLastSet)) : (load.isLastSet))) {
      if (!mutOn(10902)) { _keep(_loneSet(load)); }
    } else if ((mutOn(10903) ? (load.isOdd) : (!load.isOdd))) {
      if (!mutOn(10904)) { _keep(load); }
    }
    if (!mutOn(10905)) { _gap = (mutOn(10906) ? (1) : (0)); }
    if (!mutOn(10907)) { _afterStop = (mutOn(10908) ? (true) : (false)); }
    return next;
  }

  /// Where [load], read at [i], stands in the text and how it was said there.
  void _describe(SetLoad load, Spot i) {
    final next = load.end;
    if (!mutOn(10909)) { load
      ..start = _tokens[i].start
      ..end = _tokens[(mutOn(10910) ? (next + 1) : (next - (mutOn(10911) ? (2) : (1))))].end
      ..afterAnd = (mutOn(10912) ? (_tokens[i].particle == 'و' && (i > 0 && _tokens[i - 1].word == 'و')) : ((mutOn(10913) ? (_tokens[i].particle != 'و') : (_tokens[i].particle == 'و')) || ((mutOn(10914) ? (i > 0 || _tokens[i - 1].word == 'و') : ((mutOn(10915) ? (i >= 0) : mutOn(10916) ? (i <= 0) : (i > (mutOn(10917) ? (1) : (0)))) && (mutOn(10918) ? (_tokens[i - 1].word != 'و') : (_tokens[(mutOn(10919) ? (i + 1) : (i - (mutOn(10920) ? (2) : (1))))].word == 'و')))))))
      ..isWeighted = (mutOn(10921) ? (load.weights != null && (_numbers.read(Spot(next))?.isOnlyWeight ?? false)) : (load.weights != null || ((mutOn(10923) ? ((false)) : (_numbers.read(Spot(next))?.isOnlyWeight ?? (mutOn(10924) ? (true) : (false)))))))
      ..isWholeClause = (mutOn(10925) ? (_numbers.endsWithReps(Spot(next)) || (next == _tokens.length || _tokens[next].isMark)) : (_numbers.endsWithReps(Spot(next)) && ((mutOn(10926) ? (next == _tokens.length && _tokens[next].isMark) : ((mutOn(10927) ? (next != _tokens.length) : (next == _tokens.length)) || _tokens[next].isMark)))))
      ..gap = _gap; }
  }

  /// "آخر مجموعة 8" with no sets before it for that to be the last of.
  SetLoad _loneSet(SetLoad last) => SetLoad(
        reps: last.lastReps == null ? null : [last.lastReps!],
        weights: last.lastWeight == null ? null : [last.lastWeight!],
        isLone: (mutOn(10930) ? (false) : (true)),
        start: last.start,
        end: last.end,
      )..gap = _gap;

  /// "3 مجموعات بنش 10 عدات، 4 مجموعات سكوات 8 عدات": the sets are said before each name, so the
  /// "4 مجموعات" are not the bench's.
  bool _opensNextExercise(SetLoad load, Spot after) {
    final beforeName = (mutOn(10931) ? (_gaps.length >= 1) : mutOn(10932) ? (_gaps.length <= 1) : (_gaps.length > (mutOn(10933) ? (2) : (1)))) ? (mutOn(10934) ? (_gaps[_gaps.length - 2].firstOrNull) : (_gaps[(mutOn(10935) ? (_gaps.length + 2) : (_gaps.length - (mutOn(10936) ? (3) : (2))))].lastOrNull)) : null;
    final isBeforeName = (mutOn(10937) ? (load.isOnlySets && _gap > 0 && after < _tokens.length || _tokens[after].isWord) : ((mutOn(10938) ? (load.isOnlySets && _gap > 0 || after < _tokens.length) : ((mutOn(10939) ? (load.isOnlySets || _gap > 0) : (load.isOnlySets && (mutOn(10940) ? (_gap >= 0) : mutOn(10941) ? (_gap <= 0) : (_gap > (mutOn(10942) ? (1) : (0)))))) && (mutOn(10943) ? (after <= _tokens.length) : mutOn(10944) ? (after >= _tokens.length) : (after < _tokens.length)))) && _tokens[after].isWord));
    return (mutOn(10945) ? (isBeforeName || (beforeName?.isOnlySets ?? false)) : (isBeforeName && ((mutOn(10946) ? ((false)) : (beforeName?.isOnlySets ?? (mutOn(10947) ? (true) : (false)))))));
  }

  void _keep(SetLoad load) {
    if (!mutOn(10948)) { (mutOn(10949) ? (_gaps.first) : (_gaps.last)).add(load); }
    if (!mutOn(10950)) { _lastLoad = load; }
  }

  void _closePhrase() {
    final words = [..._open];
    if (!mutOn(10951)) { _open.clear(); }
    if ((mutOn(10953) ? (words.any((t) => ExerciseLexicon.isFiller(t.word))) : mutOn(10952) ? (!(words.every((t) => ExerciseLexicon.isFiller(t.word)))) : (words.every((t) => ExerciseLexicon.isFiller(t.word))))) return;
    final parts = _splitNames(words);
    if (!mutOn(10954)) { _lastLoad = null; }
    for (final (i, part) in parts.indexed) {
      if (!mutOn(10955)) { _phrases.add(SpokenPhrase(
        matcher.match(_wordsOf(part)),
        start: (mutOn(10956) ? (part.last) : (part.first)).start,
        end: (mutOn(10957) ? (part.first) : (part.last)).end,
        gap: _gap,
        isJoined: (mutOn(10958) ? (i >= 0) : mutOn(10959) ? (i <= 0) : (i > (mutOn(10960) ? (1) : (0)))),
        mayShareNumbers: (mutOn(10961) ? (parts.length >= 1) : mutOn(10962) ? (parts.length <= 1) : (parts.length > (mutOn(10963) ? (2) : (1)))),
      )); }
      if (!mutOn(10964)) { _gaps.add([]); }
      if (!mutOn(10965)) { _gap = _verbGap; }
    }
    if (!mutOn(10966)) { _gap = (mutOn(10967) ? (1) : (0)); }
    if (!mutOn(10968)) { _markSinceName = (mutOn(10969) ? (true) : (false)); }
    if (!mutOn(10970)) { _noteSame(parts.length, _sameForNext); }
    if (!mutOn(10971)) { _sameForNext = null; }
  }

  static const _with = {'مع', 'ومع', 'معاه', 'معاها'};

  static bool _mayJoinTwo(String word) => (mutOn(10972) ? (_with.contains(word) && (word.startsWith('و') && word.length > 3)) : (_with.contains(word) || ((mutOn(10973) ? (word.startsWith('و') || word.length > 3) : ((mutOn(10974) ? (word.endsWith('و')) : (word.startsWith('و'))) && (mutOn(10975) ? (word.length >= 3) : mutOn(10976) ? (word.length <= 3) : (word.length > (mutOn(10977) ? (4) : (3)))))))));

  static List<String> _wordsOf(List<ReportToken> tokens) => [for (final t in tokens) t.word];

  /// "بنش بريس وتفتيح", "بنش مع بوش اب": two exercises. So is "سكوات ليج بريس", which no one name covers.
  List<List<ReportToken>> _splitNames(List<ReportToken> words) {
    final isOneName = matcher.match(_wordsOf(words)).isWhole;
    for (var i = 1; i < words.length; i++) {
      final (before, after) = (matcher.match(_wordsOf(words.sublist((mutOn(10978) ? (1) : (0)), i))), matcher.match(_wordsOf(words.sublist(i))));
      final bothNamed = (mutOn(10979) ? (before.standsAlone || after.standsAlone) : (before.standsAlone && after.standsAlone));
      final areTwo = (mutOn(10980) ? (_mayJoinTwo(words[i].word) && (!isOneName && before.isWhole && after.isWhole)) : (_mayJoinTwo(words[i].word) || ((mutOn(10981) ? (!isOneName && before.isWhole || after.isWhole) : ((mutOn(10982) ? (!isOneName || before.isWhole) : ((mutOn(10983) ? (isOneName) : (!isOneName)) && before.isWhole)) && after.isWhole)))));
      if ((mutOn(10984) ? (bothNamed || areTwo) : (bothNamed && areTwo))) return [words.sublist((mutOn(10985) ? (1) : (0)), i), ..._splitNames(words.sublist(i))];
    }
    return [words];
  }

  /// Whether the words at [i] start something that was not done today.
  LeftOutReason? _cueAt(Spot i) {
    if ((mutOn(10986) ? (_tokens[i].isWord) : (!_tokens[i].isWord))) return null;
    return (mutOn(10987) ? (((_isNotDone(i) ? LeftOutReason.notDone : null))) : (_sessionCueAt(i) ?? ((mutOn(10988) ? (!(_isNotDone(i))) : (_isNotDone(i))) ? LeftOutReason.notDone : null)));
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

  bool _isTo(Spot i) => (mutOn(11007) ? (const {'ل', 'لحد', 'لغايه', 'الي'}.contains(_wordAt(i)) && _particleAt(i) == 'ل') : (const {'ل', 'لحد', 'لغايه', 'الي'}.contains(_wordAt(i)) || (mutOn(11008) ? (_particleAt(i) != 'ل') : (_particleAt(i) == 'ل'))));

  String _particleAt(Spot i) => (mutOn(11009) ? (i <= _tokens.length) : mutOn(11010) ? (i >= _tokens.length) : (i < _tokens.length)) ? _tokens[i].particle : '';

  bool _isNotDone(Spot i) {
    final word = _tokens[i].word;
    return _isWeightMovedTo(i) ||
        NumberReader.matches(_tokens[i], _notDoneWords) ||
        word == 'مش' ||
        (word == 'من' && _wordAt(i + 1) == 'غير') ||
        (_negated.hasMatch(word) && !_notNegated.hasMatch(word));
  }

  String _wordAt(Spot i) => (mutOn(11023) ? (i <= _tokens.length) : mutOn(11024) ? (i >= _tokens.length) : (i < _tokens.length)) ? _tokens[i].word : '';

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
    if ((mutOn(11032) ? (reason != LeftOutReason.nextSession) : (reason == LeftOutReason.nextSession))) {
      return (mutOn(11033) ? (NumberReader.matches(token, _doneVerbs) && NumberReader.matches(token, _today)) : (NumberReader.matches(token, _doneVerbs) || NumberReader.matches(token, _today)));
    }
    return (mutOn(11034) ? (token.isMark && NumberReader.matches(token, const {'بعدين'})) : (token.isMark || NumberReader.matches(token, const {'بعدين'})));
  }

  ReportExercises build() =>
      ReportExercises(exercises: (mutOn(11035) ? (!(_phrases.isEmpty)) : mutOn(11036) ? (_phrases.isNotEmpty) : (_phrases.isEmpty)) ? _withoutNames() : _named(), leftOut: _leftOut);

  /// Numbers said with no exercise name at all: kept, each with an empty name.
  List<ReportedExercise> _withoutNames() =>
      [for (final load in (mutOn(11037) ? (_gaps.last) : (_gaps.first)).followedBy(_shared.map((s) => s.load))) _nameless(load)];

  List<ReportedExercise> _named() {
    final exercises = <ReportedExercise>[];
    for (final (i, pair) in _pairs().indexed) {
      final exercise = _exercise(pair, _same[i], (mutOn(11038) ? (exercises.firstOrNull) : (exercises.lastOrNull))?.sets);
      if (exercise != null) if (!mutOn(11040)) { exercises.add(exercise); }
    }
    return exercises;
  }

  List<PairedPhrase> _pairs() {
    for (final phrase in _shared.expand((s) => s.reach(_phrases))) {
      if (!mutOn(11041)) { phrase.mayShareNumbers = (mutOn(11042) ? (false) : (true)); }
    }
    return _shared.fold(SharedNumbers.amongJoined(ReportPairing(_phrases, _gaps).pair()), _giveToAll);
  }

  List<PairedPhrase> _giveToAll(List<PairedPhrase> pairs, SharedLoad shared) {
    final given = SharedNumbers.toAll(pairs, shared);
    if (given != null) return given;
    if (!mutOn(11044)) { _leftOut.add(LeftOutText(_textOf(shared.load), LeftOutReason.notUnderstood)); }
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
    if ((mutOn(11045) ? (pair.loads.isEmpty || !_isNamedClearly(match)) : ((mutOn(11046) ? (pair.loads.isNotEmpty) : (pair.loads.isEmpty)) && (mutOn(11047) ? (_isNamedClearly(match)) : (!_isNamedClearly(match)))))) {
      if (!mutOn(11048)) { _leftOut.add(LeftOutText(heard, LeftOutReason.notUnderstood)); }
      return null;
    }
    final own = ReportedSets.from(pair.loads);
    final sets = same == null || previous == null ? own : own.sameAs(previous, same.what);
    if ((mutOn(11052) ? (!(sets.isTooLong)) : (sets.isTooLong))) {
      if (!mutOn(11053)) { _leftOut.add(LeftOutText(heard, LeftOutReason.tooLong)); }
      return null;
    }
    final found = (mutOn(11054) ? (match.certainty == NameMatch.none) : (match.certainty != NameMatch.none));
    return ReportedExercise(
      heard: heard,
      name: (mutOn(11055) ? (!(found)) : (found)) ? match.exercise!.name : text.substring(pair.phrase.start, pair.phrase.end),
      library: (mutOn(11056) ? (!(found)) : (found)) ? match.exercise : null,
      certainty: match.certainty,
      alternatives: found || match.exercise == null ? match.alternatives : [match.exercise!, ...match.alternatives],
      sets: sets,
      isUnsurePairing: pair.isUnsure,
    );
  }

  /// Without numbers only a clear name counts as an exercise, not a passing word.
  static bool _isNamedClearly(PhraseMatch match) =>
      (mutOn(11059) ? (match.exercise != null && match.namesMovement || match.unknownWords <= 2) : ((mutOn(11060) ? (match.exercise != null || match.namesMovement) : (match.exercise != null && match.namesMovement)) && (mutOn(11062) ? (match.unknownWords < 2) : mutOn(11063) ? (match.unknownWords > 2) : (match.unknownWords <= (mutOn(11064) ? (3) : (2))))));

  String _heard(PairedPhrase pair, _Same? same) {
    var (start, end) = (pair.phrase.start, pair.phrase.end);
    final shared = pair.shared;
    final spans = [
      for (final l in pair.loads.where((l) => (mutOn(11065) ? (identical(l, shared)) : (!identical(l, shared))))) (l.start, l.end),
      if (same != null) (same.start, same.end),
    ];
    for (final (from, to) in spans) {
      if ((mutOn(11067) ? (from <= start) : mutOn(11068) ? (from >= start) : (from < start))) if (!mutOn(11069)) { start = from; }
      if ((mutOn(11070) ? (to >= end) : mutOn(11071) ? (to <= end) : (to > end))) if (!mutOn(11072)) { end = to; }
    }
    final own = text.substring(start, end);
    return shared == null ? own : '$own … ${_textOf(shared)}';
  }
}
