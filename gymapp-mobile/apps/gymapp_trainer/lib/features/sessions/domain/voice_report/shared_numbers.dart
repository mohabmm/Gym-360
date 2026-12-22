import 'report_numbers.dart';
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
  Iterable<SpokenPhrase> reach(List<SpokenPhrase> phrases) => namesBefore > 0 ? phrases.take(namesBefore) : phrases;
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

  SharedLoad? read(Spot i) => _namedFirst(i) ?? _numbersFirst(i);

  SharedLoad? _namedFirst(Spot i) {
    final cueEnd = _cueEnd(i, _all);
    if (cueEnd == null) return null;
    final load = _setsAt(_toNumbers(cueEnd));
    return load == null ? null : SharedLoad(load, start: i, end: load.end, isClear: true);
  }

  SharedLoad? _numbersFirst(Spot i) {
    final load = _setsAt(i);
    final cueEnd = load == null ? null : _cueEnd(Spot(load.end), _allAfterNumbers);
    if (cueEnd == null || !_isMarkOrEnd(cueEnd)) return null;
    return SharedLoad(load!, start: i, end: cueEnd, isClear: false);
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
    final load = i < _tokens.length ? _numbers.read(i) : null;
    return load?.sets == null ? null : load;
  }

  TokenKind? _kindAt(Spot i) => i < _tokens.length ? _tokens[i].kind : null;

  bool _isMarkOrEnd(Spot i) => const {null, TokenKind.comma, TokenKind.stop}.contains(_kindAt(i));

  bool _is(Spot i, Set<String> words) => i < _tokens.length && NumberReader.matches(_tokens[i], words);
}

/// Gives exercises said without numbers the ones the coach meant for them too.
abstract final class SharedNumbers {
  /// "بنش بريس مع بوش اب 3 في 12": both did 3 × 12, as far as the words tell, so both are marked.
  /// The weight stays with the exercise it was said next to.
  static List<PairedPhrase> amongJoined(List<PairedPhrase> pairs) {
    final out = [...pairs];
    for (final run in _joinedRuns(pairs)) {
      final givers = run.where((i) => pairs[i].hasSets).toList();
      if (givers.length != 1) continue;
      final given = [for (final l in pairs[givers.single].loads) if (!l.isOnlyWeight) l.withoutWeight()];
      for (final i in run) {
        out[i] = pairs[i].marked(adding: i == givers.single ? const [] : given);
      }
    }
    return out;
  }

  static List<List<int>> _joinedRuns(List<PairedPhrase> pairs) {
    final runs = <List<int>>[];
    for (final (i, pair) in pairs.indexed) {
      pair.phrase.isJoined ? runs.last.add(i) : runs.add([i]);
    }
    return runs.where((r) => r.length > 1).toList();
  }

  /// Gives [shared] to the exercises before it that have no sets, or to the ones after it when none
  /// is waiting. Null when there is no such exercise.
  static List<PairedPhrase>? toAll(List<PairedPhrase> pairs, SharedLoad shared) {
    final before = pairs.take(shared.namesBefore);
    final waitsBefore = before.any(_waits);
    final isClear = shared.isClear && waitsBefore && !before.any((p) => p.hasSets);
    var found = false;
    final out = <PairedPhrase>[];
    for (final (i, pair) in pairs.indexed) {
      final isTarget = _waits(pair) && (i < shared.namesBefore) == waitsBefore;
      found |= isTarget;
      out.add(isTarget ? pair.sharing(shared.load, isClear: isClear) : pair);
    }
    return found ? out : null;
  }

  static bool _waits(PairedPhrase pair) =>
      !pair.hasSets && pair.phrase.match.exercise != null && pair.phrase.match.unknownWords <= 2;
}
