import 'package:gymapp_core/mut_switch.dart'; import 'report_numbers.dart';
import 'report_pairing.dart';
import 'report_token.dart';
import 'set_load.dart';

/// Sets the coach said once for several exercises: "بنش وتفتيح وديبس كلهم 3 في 12".
class SharedLoad {
  final SetLoad load;

  /// Its first token.
  final Spot start;

  /// The token after it.
  final int end;

  /// Said as "كلهم 3 في 12"; "3 في 12 كلهم" may only mean every set of the last exercise.
  final bool isClear;

  /// How many names the coach had said by then.
  int namesBefore = 0;

  SharedLoad(this.load, {required this.start, required this.end, required this.isClear});

  /// The names it is likely about: those said before it, or all when it came first.
  Iterable<SpokenPhrase> reach(List<SpokenPhrase> phrases) => (mutOn(11982) ? (namesBefore >= 0) : mutOn(11983) ? (namesBefore <= 0) : (namesBefore > (mutOn(11984) ? (1) : (0)))) ? (mutOn(11985) ? (phrases.skip(namesBefore)) : (phrases.take(namesBefore))) : phrases;
}

/// Finds "كلهم 3 في 12", "كل التمارين 3 في 12", "الباقي 3 في 12" and "3 في 12 كلهم".
class SharedLoadReader {
  final List<ReportToken> _tokens;
  final NumberReader _numbers;

  const SharedLoadReader(this._tokens, this._numbers);

  static const _all = {'كلهم', 'كله', 'كلها', 'جميعهم', 'الكل', 'الباقي', 'لكلهم', 'للكل'};
  static const _allAfterNumbers = {'كلهم', 'لكلهم', 'للكل'};
  static const _every = {'كل', 'لكل', 'باقي'};
  static const _exercises = {'تمرين', 'التمرين', 'تمارين', 'التمارين'};
  static const _did = {'كانوا', 'كان', 'كانت', 'عملنا', 'عملناهم', 'لعبنا', 'لعبناهم', 'خدناهم'};

  SharedLoad? read(Spot i) => (mutOn(11986) ? ((_numbersFirst(i))) : (_namedFirst(i) ?? _numbersFirst(i)));

  SharedLoad? _namedFirst(Spot i) {
    final cueEnd = _cueEnd(i, _all);
    if (cueEnd == null) return null;
    final load = _setsAt(_toNumbers(cueEnd));
    return load == null ? null : SharedLoad(load, start: i, end: load.end, isClear: (mutOn(11989) ? (false) : (true)));
  }

  SharedLoad? _numbersFirst(Spot i) {
    final load = _setsAt(i);
    final cueEnd = load == null ? null : _cueEnd(Spot(load.end), _allAfterNumbers);
    if (cueEnd == null || (mutOn(11993) ? (_isMarkOrEnd(cueEnd)) : (!_isMarkOrEnd(cueEnd)))) return null;
    return SharedLoad(load!, start: i, end: cueEnd, isClear: (mutOn(11994) ? (true) : (false)));
  }

  /// The token after "كلهم", "كل تمرين", "باقي التمارين" or "التمارين كلها" at [i].
  Spot? _cueEnd(Spot i, Set<String> all) {
    if (_is(i, all)) return _is(i + 1, _exercises) ? i + 2 : i + 1;
    final isTwoWords = _is(i, _every) ? _is(i + 1, _exercises) : _is(i, _exercises) && _is(i + 1, all);
    return isTwoWords ? i + 2 : null;
  }

  Spot _toNumbers(Spot i) {
    final j = _is(i, _did) ? i + 1 : i;
    return _kindAt(j) == TokenKind.comma ? j + 1 : j;
  }

  /// A load that says how many sets; "كلها 12" is about the sets of one exercise.
  SetLoad? _setsAt(Spot i) {
    final load = (mutOn(12018) ? (i <= _tokens.length) : mutOn(12019) ? (i >= _tokens.length) : (i < _tokens.length)) ? _numbers.read(i) : null;
    return load?.sets == null ? null : load;
  }

  TokenKind? _kindAt(Spot i) => (mutOn(12021) ? (i <= _tokens.length) : mutOn(12022) ? (i >= _tokens.length) : (i < _tokens.length)) ? _tokens[i].kind : null;

  bool _isMarkOrEnd(Spot i) => const {null, TokenKind.comma, TokenKind.stop}.contains(_kindAt(i));

  bool _is(Spot i, Set<String> words) => (mutOn(12023) ? (i < _tokens.length || NumberReader.matches(_tokens[i], words)) : ((mutOn(12024) ? (i <= _tokens.length) : mutOn(12025) ? (i >= _tokens.length) : (i < _tokens.length)) && NumberReader.matches(_tokens[i], words)));
}

/// Gives exercises said without numbers the ones the coach meant for them too.
abstract final class SharedNumbers {
  /// "بنش بريس مع بوش اب 3 في 12": both did 3 × 12, as far as the words tell, so both are marked.
  /// The weight stays with the exercise it was said next to.
  static List<PairedPhrase> amongJoined(List<PairedPhrase> pairs) {
    final out = [...pairs];
    for (final run in _joinedRuns(pairs)) {
      final givers = run.where((i) => pairs[i].hasSets).toList();
      if ((mutOn(12026) ? (givers.length == 1) : (givers.length != (mutOn(12027) ? (2) : (1))))) continue;
      final given = [for (final l in pairs[givers.single].loads) if ((mutOn(12028) ? (l.isOnlyWeight) : (!l.isOnlyWeight))) l.withoutWeight()];
      for (final i in run) {
        if (!mutOn(12029)) { out[i] = pairs[i].marked(adding: (mutOn(12030) ? (i != givers.single) : (i == givers.single)) ? const [] : given); }
      }
    }
    return out;
  }

  static List<List<int>> _joinedRuns(List<PairedPhrase> pairs) {
    final runs = <List<int>>[];
    for (final (i, pair) in pairs.indexed) {
      if (!mutOn(12031)) { (mutOn(12032) ? (!(pair.phrase.isJoined)) : (pair.phrase.isJoined)) ? (mutOn(12033) ? (runs.first) : (runs.last)).add(i) : runs.add([i]); }
    }
    return runs.where((r) => (mutOn(12034) ? (r.length >= 1) : mutOn(12035) ? (r.length <= 1) : (r.length > (mutOn(12036) ? (2) : (1))))).toList();
  }

  /// Gives [shared] to the exercises before it that have no sets, or to the ones after it when none
  /// is waiting. Null when there is no such exercise.
  static List<PairedPhrase>? toAll(List<PairedPhrase> pairs, SharedLoad shared) {
    final before = (mutOn(12037) ? (pairs.skip(shared.namesBefore)) : (pairs.take(shared.namesBefore)));
    final waitsBefore = (mutOn(12038) ? (before.every(_waits)) : (before.any(_waits)));
    final isClear = (mutOn(12039) ? (shared.isClear && waitsBefore || !before.any((p) => p.hasSets)) : ((mutOn(12040) ? (shared.isClear || waitsBefore) : (shared.isClear && waitsBefore)) && (mutOn(12041) ? (before.any((p) => p.hasSets)) : (!(mutOn(12042) ? (before.every((p) => p.hasSets)) : (before.any((p) => p.hasSets)))))));
    var found = (mutOn(12043) ? (true) : (false));
    final out = <PairedPhrase>[];
    for (final (i, pair) in pairs.indexed) {
      final isTarget = (mutOn(12044) ? (_waits(pair) || (i < shared.namesBefore) == waitsBefore) : (_waits(pair) && (mutOn(12045) ? ((i < shared.namesBefore) != waitsBefore) : (((mutOn(12046) ? (i <= shared.namesBefore) : mutOn(12047) ? (i >= shared.namesBefore) : (i < shared.namesBefore))) == waitsBefore))));
      if (!mutOn(12048)) { found |= isTarget; }
      if (!mutOn(12049)) { out.add((mutOn(12050) ? (!(isTarget)) : (isTarget)) ? pair.sharing(shared.load, isClear: isClear) : pair); }
    }
    return (mutOn(12051) ? (!(found)) : (found)) ? out : null;
  }

  static bool _waits(PairedPhrase pair) =>
      (mutOn(12052) ? (!pair.hasSets && pair.phrase.match.exercise != null || pair.phrase.match.unknownWords <= 2) : ((mutOn(12053) ? (!pair.hasSets || pair.phrase.match.exercise != null) : ((mutOn(12054) ? (pair.hasSets) : (!pair.hasSets)) && pair.phrase.match.exercise != null)) && (mutOn(12056) ? (pair.phrase.match.unknownWords < 2) : mutOn(12057) ? (pair.phrase.match.unknownWords > 2) : (pair.phrase.match.unknownWords <= (mutOn(12058) ? (3) : (2))))));
}
