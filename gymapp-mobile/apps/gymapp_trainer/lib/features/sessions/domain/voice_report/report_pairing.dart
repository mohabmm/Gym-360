import 'exercise_matcher.dart';
import 'set_load.dart';

/// A stretch of words between numbers: an exercise's name, or a remark.
class SpokenPhrase {
  final PhraseMatch match;
  final int start;
  final int end;
  final double gap;

  /// Said together with the name before it: "… مع بوش اب", "… وتفتيح".
  final bool isJoined;

  /// Its numbers may have been said for several exercises at once, so having none of its own is fine.
  bool mayShareNumbers;

  SpokenPhrase(
    this.match, {
    required this.start,
    required this.end,
    required this.gap,
    this.isJoined = false,
    this.mayShareNumbers = false,
  });
}

/// An exercise with the numbers that belong to it.
class PairedPhrase {
  final SpokenPhrase phrase;
  final List<SetLoad> loads;

  /// The numbers could almost as well belong to the exercise next to it.
  final bool isUnsure;

  /// The one of [loads] that was said for all the exercises ("كلهم 3 في 12").
  final SetLoad? shared;

  const PairedPhrase(this.phrase, this.loads, {this.isUnsure = false, this.shared});

  bool get hasSets => loads.any((l) => !l.isOnlyWeight);

  PairedPhrase marked({List<SetLoad> adding = const []}) =>
      PairedPhrase(phrase, [...loads, ...adding], isUnsure: true, shared: shared);

  PairedPhrase sharing(SetLoad load, {required bool isClear}) =>
      PairedPhrase(phrase, [...loads, load], isUnsure: isUnsure || !isClear, shared: load);
}

/// Decides which numbers belong to which exercise. Coaches say both "بنش بريس 3 في 10" and
/// "3 في 10 بنش بريس", mix them, and speech to text puts commas in the wrong place, so every way
/// to share the numbers between neighbours is costed and the cheapest wins; when another way is
/// nearly as cheap the exercises it would change are marked unsure.
class ReportPairing {
  final List<SpokenPhrase> phrases;

  /// Loads before the first phrase, between each two, and after the last one.
  final List<List<SetLoad>> gaps;

  const ReportPairing(this.phrases, this.gaps);

  // Costs, found by trying real and made-up reports.
  static const _exerciseWithoutNumbers = 2.0;
  static const _exerciseSharingNumbers = 0.3;
  static const _setsBeforeName = 0.1;
  static const _remarkWithNumbers = 0.7;
  static const _numbersOnBothSides = 1.5;
  static const _changesSide = 0.8;
  static const _oneMoreLoad = 0.6;
  static const _secondWeight = 1.5;
  static const _timeAfterName = 0.4;
  static const _weightBeforeName = 0.3;
  static const _tiedWeightBeforeName = 1.3;
  static const _unsureWithin = 0.6;
  static const _keptPerState = 3;

  List<PairedPhrase> pair() {
    var options = [_Option.start(gaps.first, _before(gaps.first, phrases.first))];
    for (var i = 0; i < phrases.length; i++) {
      options = _cheapest([for (final o in options) ..._next(o, i)]);
    }
    options.sort((a, b) => a.cost.compareTo(b.cost));
    final best = _share(options.first);
    final others = [
      for (final o in options.skip(1))
        if (o.cost - options.first.cost < _unsureWithin) _share(o),
    ];
    return [
      for (final (i, phrase) in phrases.indexed)
        PairedPhrase(phrase, best[i], isUnsure: others.any((o) => !_same(o[i], best[i]))),
    ];
  }

  static bool _same(List<SetLoad> a, List<SetLoad> b) =>
      a.length == b.length && a.indexed.every((e) => identical(e.$2, b[e.$1]));

  /// Every way to split the numbers after phrase [i] between it and the next phrase.
  Iterable<_Option> _next(_Option option, int i) sync* {
    final gap = gaps[i + 1];
    final isLast = i == phrases.length - 1;
    for (var k = isLast ? gap.length : 0; k <= gap.length; k++) {
      final (own, side) = _ownCost(option, i, gap.sublist(0, k), gap);
      final rest = gap.sublist(k);
      final before = rest.isEmpty ? 0.0 : _before(rest, phrases[i + 1]) + _turnCost(side, rest);
      yield option.then(k, rest, cost: own + before, side: rest.isEmpty || rest.every((l) => l.isOnlyWeight) ? side : _Side.before);
    }
  }

  static double _turnCost(_Side? side, List<SetLoad> rest) {
    final natural = rest.every((l) => l.isOnlyTime || l.isOnlySets || l.isOnlyWeight);
    return side == _Side.after && !natural ? _changesSide : 0;
  }

  /// The cost of phrase [i] taking [mine] after it, with what [option] already gave it before it.
  (double, _Side?) _ownCost(_Option option, int i, List<SetLoad> mine, List<SetLoad> gap) {
    final sets = mine.where((l) => !l.isOnlyWeight).toList();
    final completes = option.isOnlySets && sets.isNotEmpty && sets.first.completesSets;
    final extraLoads = option.setLoads + sets.length - (completes ? 2 : 1);
    final cost = _after(mine) +
        _weightCost(option, mine) +
        _phraseCost(i, option.count + mine.length) +
        (extraLoads > 0 ? extraLoads * _oneMoreLoad : 0);
    if (completes || sets.isEmpty) return (cost, option.side);
    return (cost + _switchCost(option), _Side.after);
  }

  /// Sets said after a name when the numbers so far came before the names, or this one already had some.
  static double _switchCost(_Option option) =>
      (option.side == _Side.before ? _changesSide : 0) +
      (option.count > 0 && !option.isOnlyWeights ? _numbersOnBothSides : 0);

  double _phraseCost(int i, int loads) {
    final isExercise = phrases[i].match.isExercise;
    if (loads > 0) return isExercise ? 0 : _remarkWithNumbers;
    if (!isExercise) return 0;
    return phrases[i].mayShareNumbers ? _exerciseSharingNumbers : _exerciseWithoutNumbers;
  }

  static double _weightCost(_Option option, List<SetLoad> mine) {
    var cost = 0.0;
    if (option.hasWeight && mine.any((l) => l.weights != null)) cost += _secondWeight;
    final firstWeight = mine.indexWhere((l) => l.weights != null);
    if (firstWeight >= 0 && mine.skip(firstWeight + 1).any((l) => l.isOnlyWeight)) cost += _secondWeight;
    return cost;
  }

  /// Numbers said after the name: how far each stands from it.
  static double _after(List<SetLoad> loads) {
    var gap = 0.0;
    var cost = 0.0;
    for (final l in loads) {
      gap += l.gap;
      cost += gap + (l.isOnlyTime ? _timeAfterName : 0);
    }
    return cost;
  }

  /// Numbers said before the name.
  static double _before(List<SetLoad> loads, SpokenPhrase phrase) {
    var gap = phrase.gap;
    var cost = 0.0;
    for (final l in loads.reversed) {
      cost += gap + _beforeName(l);
      gap += l.gap;
    }
    return cost;
  }

  static double _beforeName(SetLoad load) {
    if (!load.isOnlyWeight) return _setsBeforeName;
    return load.tied ? _tiedWeightBeforeName : _weightBeforeName;
  }

  static List<_Option> _cheapest(List<_Option> options) {
    options.sort((a, b) => a.cost.compareTo(b.cost));
    final kept = <Object, int>{};
    return [
      for (final o in options)
        if ((kept[o.state] = (kept[o.state] ?? 0) + 1) <= _keptPerState) o,
    ];
  }

  List<List<SetLoad>> _share(_Option option) {
    final loads = [for (final _ in phrases) <SetLoad>[]];
    loads.first.addAll(gaps.first);
    for (final (i, k) in option.splits.indexed) {
      loads[i].addAll(gaps[i + 1].take(k));
      if (i + 1 < loads.length) loads[i + 1].addAll(gaps[i + 1].skip(k));
    }
    return loads;
  }
}

/// Which side of the names the numbers have been on.
enum _Side { before, after }

/// One way to share the numbers so far; the fields describe what the next phrase was given.
class _Option {
  final double cost;
  final List<int> splits;
  final _Side? side;
  final List<SetLoad> _given;

  const _Option(this.cost, this.splits, this.side, this._given);

  factory _Option.start(List<SetLoad> given, double cost) =>
      _Option(cost, const [], given.every((l) => l.isOnlyWeight) ? null : _Side.before, given);

  int get count => _given.length;
  int get setLoads => _given.where((l) => !l.isOnlyWeight).length;
  bool get hasWeight => _given.any((l) => l.weights != null);
  bool get isOnlySets => _given.length == 1 && _given.first.isOnlySets;
  bool get isOnlyWeights => _given.isNotEmpty && _given.every((l) => l.isOnlyWeight);

  /// Options that look the same to the phrases still to come.
  Object get state => (count > 0, side, isOnlySets, isOnlyWeights);

  _Option then(int split, List<SetLoad> given, {required double cost, required _Side? side}) =>
      _Option(this.cost + cost, [...splits, split], side, given);
}
