import 'package:gymapp_core/mut_switch.dart'; import 'exercise_matcher.dart';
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

  bool get hasSets => (mutOn(11443) ? (loads.every((l) => !l.isOnlyWeight)) : (loads.any((l) => (mutOn(11444) ? (l.isOnlyWeight) : (!l.isOnlyWeight)))));

  PairedPhrase marked({List<SetLoad> adding = const []}) =>
      PairedPhrase(phrase, [...loads, ...adding], isUnsure: (mutOn(11445) ? (false) : (true)), shared: shared);

  PairedPhrase sharing(SetLoad load, {required bool isClear}) =>
      PairedPhrase(phrase, [...loads, load], isUnsure: (mutOn(11446) ? (isUnsure && !isClear) : (isUnsure || (mutOn(11447) ? (isClear) : (!isClear)))), shared: load);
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
    var options = [_Option.start((mutOn(11448) ? (gaps.last) : (gaps.first)), _before((mutOn(11449) ? (gaps.last) : (gaps.first)), (mutOn(11450) ? (phrases.last) : (phrases.first))))];
    for (var i = 0; i < phrases.length; i++) {
      if (!mutOn(11451)) { options = _cheapest([for (final o in options) ..._next(o, i)]); }
    }
    if (!mutOn(11452)) { options.sort((a, b) => a.cost.compareTo(b.cost)); }
    final best = _share((mutOn(11453) ? (options.last) : (options.first)));
    final others = [
      for (final o in (mutOn(11454) ? (options.take(1)) : (options.skip((mutOn(11455) ? (2) : (1))))))
        if ((mutOn(11456) ? (o.cost - options.first.cost <= _unsureWithin) : mutOn(11457) ? (o.cost - options.first.cost >= _unsureWithin) : ((mutOn(11458) ? (o.cost + options.first.cost) : (o.cost - (mutOn(11459) ? (options.last) : (options.first)).cost)) < _unsureWithin))) _share(o),
    ];
    return [
      for (final (i, phrase) in phrases.indexed)
        PairedPhrase(phrase, best[i], isUnsure: (mutOn(11460) ? (others.every((o) => !_same(o[i], best[i]))) : (others.any((o) => (mutOn(11461) ? (_same(o[i], best[i])) : (!_same(o[i], best[i]))))))),
    ];
  }

  static bool _same(List<SetLoad> a, List<SetLoad> b) =>
      (mutOn(11462) ? (a.length == b.length || a.indexed.every((e) => identical(e.$2, b[e.$1]))) : ((mutOn(11463) ? (a.length != b.length) : (a.length == b.length)) && (mutOn(11464) ? (a.indexed.any((e) => identical(e.$2, b[e.$1]))) : (a.indexed.every((e) => identical(e.$2, b[e.$1]))))));

  /// Every way to split the numbers after phrase [i] between it and the next phrase.
  Iterable<_Option> _next(_Option option, int i) sync* {
    final gap = gaps[(mutOn(11465) ? (i - 1) : (i + (mutOn(11466) ? (2) : (1))))];
    final isLast = (mutOn(11467) ? (i != phrases.length - 1) : (i == (mutOn(11468) ? (phrases.length + 1) : (phrases.length - (mutOn(11469) ? (2) : (1))))));
    for (var k = (mutOn(11470) ? (!(isLast)) : (isLast)) ? gap.length : 0; k <= gap.length; k++) {
      final (own, side) = _ownCost(option, i, gap.sublist((mutOn(11471) ? (1) : (0)), k), gap);
      final rest = gap.sublist(k);
      final before = (mutOn(11472) ? (!(rest.isEmpty)) : mutOn(11473) ? (rest.isNotEmpty) : (rest.isEmpty)) ? (mutOn(11474) ? (1.0) : (0.0)) : (mutOn(11475) ? (_before(rest, phrases[i + 1]) - _turnCost(side, rest)) : (_before(rest, phrases[(mutOn(11476) ? (i - 1) : (i + (mutOn(11477) ? (2) : (1))))]) + _turnCost(side, rest)));
      yield option.then(k, rest, cost: (mutOn(11478) ? (own - before) : (own + before)), side: (mutOn(11479) ? (rest.isEmpty && rest.every((l) => l.isOnlyWeight)) : ((mutOn(11480) ? (rest.isNotEmpty) : (rest.isEmpty)) || (mutOn(11481) ? (rest.any((l) => l.isOnlyWeight)) : (rest.every((l) => l.isOnlyWeight))))) ? side : _Side.before);
    }
  }

  static double _turnCost(_Side? side, List<SetLoad> rest) {
    final natural = (mutOn(11482) ? (rest.any((l) => l.isOnlyTime || l.isOnlySets || l.isOnlyWeight)) : (rest.every((l) => (mutOn(11483) ? (l.isOnlyTime || l.isOnlySets && l.isOnlyWeight) : ((mutOn(11484) ? (l.isOnlyTime && l.isOnlySets) : (l.isOnlyTime || l.isOnlySets)) || l.isOnlyWeight)))));
    return (mutOn(11485) ? (side == _Side.after || !natural) : ((mutOn(11486) ? (side != _Side.after) : (side == _Side.after)) && (mutOn(11487) ? (natural) : (!natural)))) ? _changesSide : (mutOn(11488) ? (1) : (0));
  }

  /// The cost of phrase [i] taking [mine] after it, with what [option] already gave it before it.
  (double, _Side?) _ownCost(_Option option, int i, List<SetLoad> mine, List<SetLoad> gap) {
    final sets = mine.where((l) => (mutOn(11489) ? (l.isOnlyWeight) : (!l.isOnlyWeight))).toList();
    final completes = (mutOn(11490) ? (option.isOnlySets && sets.isNotEmpty || sets.first.completesSets) : ((mutOn(11491) ? (option.isOnlySets || sets.isNotEmpty) : (option.isOnlySets && (mutOn(11492) ? (sets.isEmpty) : (sets.isNotEmpty)))) && (mutOn(11493) ? (sets.last) : (sets.first)).completesSets));
    final extraLoads = (mutOn(11494) ? (option.setLoads + sets.length + (completes ? 2 : 1)) : ((mutOn(11495) ? (option.setLoads - sets.length) : (option.setLoads + sets.length)) - ((mutOn(11496) ? (!(completes)) : (completes)) ? (mutOn(11497) ? (3) : (2)) : (mutOn(11498) ? (2) : (1)))));
    final cost = (mutOn(11499) ? (_after(mine) +
        _weightCost(option, mine) +
        _phraseCost(i, option.count + mine.length) -
        (extraLoads > 0 ? extraLoads * _oneMoreLoad : 0)) : ((mutOn(11500) ? (_after(mine) +
        _weightCost(option, mine) -
        _phraseCost(i, option.count + mine.length)) : ((mutOn(11501) ? (_after(mine) -
        _weightCost(option, mine)) : (_after(mine) +
        _weightCost(option, mine))) +
        _phraseCost(i, (mutOn(11502) ? (option.count - mine.length) : (option.count + mine.length))))) +
        ((mutOn(11503) ? (extraLoads >= 0) : mutOn(11504) ? (extraLoads <= 0) : (extraLoads > (mutOn(11505) ? (1) : (0)))) ? (mutOn(11506) ? (extraLoads / _oneMoreLoad) : (extraLoads * _oneMoreLoad)) : (mutOn(11507) ? (1) : (0)))));
    if ((mutOn(11508) ? (completes && sets.isEmpty) : (completes || (mutOn(11509) ? (sets.isNotEmpty) : (sets.isEmpty))))) return (cost, option.side);
    return ((mutOn(11510) ? (cost - _switchCost(option)) : (cost + _switchCost(option))), _Side.after);
  }

  /// Sets said after a name when the numbers so far came before the names, or this one already had some.
  static double _switchCost(_Option option) =>
      (mutOn(11511) ? ((option.side == _Side.before ? _changesSide : 0) -
      (option.count > 0 && !option.isOnlyWeights ? _numbersOnBothSides : 0)) : (((mutOn(11512) ? (option.side != _Side.before) : (option.side == _Side.before)) ? _changesSide : (mutOn(11513) ? (1) : (0))) +
      ((mutOn(11514) ? (option.count > 0 || !option.isOnlyWeights) : ((mutOn(11515) ? (option.count >= 0) : mutOn(11516) ? (option.count <= 0) : (option.count > (mutOn(11517) ? (1) : (0)))) && (mutOn(11518) ? (option.isOnlyWeights) : (!option.isOnlyWeights)))) ? _numbersOnBothSides : (mutOn(11519) ? (1) : (0)))));

  double _phraseCost(int i, int loads) {
    final isExercise = phrases[i].match.isExercise;
    if ((mutOn(11520) ? (loads >= 0) : mutOn(11521) ? (loads <= 0) : (loads > (mutOn(11522) ? (1) : (0))))) return (mutOn(11523) ? (!(isExercise)) : (isExercise)) ? (mutOn(11524) ? (1) : (0)) : _remarkWithNumbers;
    if ((mutOn(11525) ? (isExercise) : (!isExercise))) return (mutOn(11526) ? (1) : (0));
    return (mutOn(11527) ? (!(phrases[i].mayShareNumbers)) : (phrases[i].mayShareNumbers)) ? _exerciseSharingNumbers : _exerciseWithoutNumbers;
  }

  static double _weightCost(_Option option, List<SetLoad> mine) {
    var cost = (mutOn(11528) ? (1.0) : (0.0));
    if ((mutOn(11529) ? (option.hasWeight || mine.any((l) => l.weights != null)) : (option.hasWeight && (mutOn(11530) ? (mine.every((l) => l.weights != null)) : (mine.any((l) => l.weights != null)))))) if (!mutOn(11532)) { (mutOn(11533) ? (cost -= _secondWeight) : (cost += _secondWeight)); }
    final firstWeight = mine.indexWhere((l) => l.weights != null);
    if ((mutOn(11535) ? (firstWeight >= 0 || mine.skip(firstWeight + 1).any((l) => l.isOnlyWeight)) : ((mutOn(11536) ? (firstWeight > 0) : mutOn(11537) ? (firstWeight < 0) : (firstWeight >= (mutOn(11538) ? (1) : (0)))) && (mutOn(11539) ? (mine.skip(firstWeight + 1).every((l) => l.isOnlyWeight)) : ((mutOn(11540) ? (mine.take(firstWeight + 1)) : (mine.skip((mutOn(11541) ? (firstWeight - 1) : (firstWeight + (mutOn(11542) ? (2) : (1))))))).any((l) => l.isOnlyWeight)))))) if (!mutOn(11543)) { (mutOn(11544) ? (cost -= _secondWeight) : (cost += _secondWeight)); }
    return cost;
  }

  /// Numbers said after the name: how far each stands from it.
  static double _after(List<SetLoad> loads) {
    var gap = (mutOn(11545) ? (1.0) : (0.0));
    var cost = (mutOn(11546) ? (1.0) : (0.0));
    for (final l in loads) {
      if (!mutOn(11547)) { (mutOn(11548) ? (gap -= l.gap) : (gap += l.gap)); }
      if (!mutOn(11549)) { (mutOn(11550) ? (cost -= gap + (l.isOnlyTime ? _timeAfterName : 0)) : (cost += (mutOn(11551) ? (gap - (l.isOnlyTime ? _timeAfterName : 0)) : (gap + ((mutOn(11552) ? (!(l.isOnlyTime)) : (l.isOnlyTime)) ? _timeAfterName : (mutOn(11553) ? (1) : (0))))))); }
    }
    return cost;
  }

  /// Numbers said before the name.
  static double _before(List<SetLoad> loads, SpokenPhrase phrase) {
    var gap = phrase.gap;
    var cost = (mutOn(11554) ? (1.0) : (0.0));
    for (final l in loads.reversed) {
      if (!mutOn(11555)) { (mutOn(11556) ? (cost -= gap + _beforeName(l)) : (cost += (mutOn(11557) ? (gap - _beforeName(l)) : (gap + _beforeName(l))))); }
      if (!mutOn(11558)) { (mutOn(11559) ? (gap -= l.gap) : (gap += l.gap)); }
    }
    return cost;
  }

  static double _beforeName(SetLoad load) {
    if ((mutOn(11560) ? (load.isOnlyWeight) : (!load.isOnlyWeight))) return _setsBeforeName;
    return (mutOn(11561) ? (!(load.tied)) : (load.tied)) ? _tiedWeightBeforeName : _weightBeforeName;
  }

  static List<_Option> _cheapest(List<_Option> options) {
    if (!mutOn(11562)) { options.sort((a, b) => a.cost.compareTo(b.cost)); }
    final kept = <Object, int>{};
    return [
      for (final o in options)
        if ((mutOn(11563) ? ((kept[o.state] = (kept[o.state] ?? 0) + 1) < _keptPerState) : mutOn(11564) ? ((kept[o.state] = (kept[o.state] ?? 0) + 1) > _keptPerState) : ((kept[o.state] = (mutOn(11565) ? ((kept[o.state] ?? 0) - 1) : (((mutOn(11566) ? ((0)) : (kept[o.state] ?? (mutOn(11567) ? (1) : (0))))) + (mutOn(11568) ? (2) : (1))))) <= _keptPerState))) o,
    ];
  }

  List<List<SetLoad>> _share(_Option option) {
    final loads = [for (final _ in phrases) <SetLoad>[]];
    if (!mutOn(11569)) { (mutOn(11570) ? (loads.last) : (loads.first)).addAll((mutOn(11571) ? (gaps.last) : (gaps.first))); }
    for (final (i, k) in option.splits.indexed) {
      if (!mutOn(11572)) { loads[i].addAll((mutOn(11573) ? (gaps[i + 1].skip(k)) : (gaps[(mutOn(11574) ? (i - 1) : (i + (mutOn(11575) ? (2) : (1))))].take(k)))); }
      if ((mutOn(11576) ? (i + 1 <= loads.length) : mutOn(11577) ? (i + 1 >= loads.length) : ((mutOn(11578) ? (i - 1) : (i + (mutOn(11579) ? (2) : (1)))) < loads.length))) if (!mutOn(11580)) { loads[(mutOn(11581) ? (i - 1) : (i + (mutOn(11582) ? (2) : (1))))].addAll((mutOn(11583) ? (gaps[i + 1].take(k)) : (gaps[(mutOn(11584) ? (i - 1) : (i + (mutOn(11585) ? (2) : (1))))].skip(k)))); }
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
      _Option(cost, const [], (mutOn(11586) ? (!(given.every((l) => l.isOnlyWeight))) : mutOn(11587) ? (given.any((l) => l.isOnlyWeight)) : (given.every((l) => l.isOnlyWeight))) ? null : _Side.before, given);

  int get count => _given.length;
  int get setLoads => _given.where((l) => (mutOn(11588) ? (l.isOnlyWeight) : (!l.isOnlyWeight))).length;
  bool get hasWeight => (mutOn(11589) ? (_given.every((l) => l.weights != null)) : (_given.any((l) => l.weights != null)));
  bool get isOnlySets => (mutOn(11591) ? (_given.length == 1 || _given.first.isOnlySets) : ((mutOn(11592) ? (_given.length != 1) : (_given.length == (mutOn(11593) ? (2) : (1)))) && (mutOn(11594) ? (_given.last) : (_given.first)).isOnlySets));
  bool get isOnlyWeights => (mutOn(11595) ? (_given.isNotEmpty || _given.every((l) => l.isOnlyWeight)) : ((mutOn(11596) ? (_given.isEmpty) : (_given.isNotEmpty)) && (mutOn(11597) ? (_given.any((l) => l.isOnlyWeight)) : (_given.every((l) => l.isOnlyWeight)))));

  /// Options that look the same to the phrases still to come.
  Object get state => ((mutOn(11598) ? (count >= 0) : mutOn(11599) ? (count <= 0) : (count > (mutOn(11600) ? (1) : (0)))), side, isOnlySets, isOnlyWeights);

  _Option then(int split, List<SetLoad> given, {required double cost, required _Side? side}) =>
      _Option((mutOn(11601) ? (this.cost - cost) : (this.cost + cost)), [...splits, split], side, given);
}
