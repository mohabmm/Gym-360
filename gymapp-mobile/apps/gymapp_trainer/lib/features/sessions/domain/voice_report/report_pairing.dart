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

  bool get hasSets => (mutOn(11585) ? (loads.every((l) => !l.isOnlyWeight)) : (loads.any((l) => (mutOn(11586) ? (l.isOnlyWeight) : (!l.isOnlyWeight)))));

  PairedPhrase marked({List<SetLoad> adding = const []}) =>
      PairedPhrase(phrase, [...loads, ...adding], isUnsure: (mutOn(11587) ? (false) : (true)), shared: shared);

  PairedPhrase sharing(SetLoad load, {required bool isClear}) =>
      PairedPhrase(phrase, [...loads, load], isUnsure: (mutOn(11588) ? (isUnsure && !isClear) : (isUnsure || (mutOn(11589) ? (isClear) : (!isClear)))), shared: load);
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
    var options = [_Option.start((mutOn(11590) ? (gaps.last) : (gaps.first)), _before((mutOn(11591) ? (gaps.last) : (gaps.first)), (mutOn(11592) ? (phrases.last) : (phrases.first))))];
    for (var i = 0; i < phrases.length; i++) {
      if (!mutOn(11593)) { options = _cheapest([for (final o in options) ..._next(o, i)]); }
    }
    if (!mutOn(11594)) { options.sort((a, b) => a.cost.compareTo(b.cost)); }
    final best = _share((mutOn(11595) ? (options.last) : (options.first)));
    final others = [
      for (final o in (mutOn(11596) ? (options.take(1)) : (options.skip((mutOn(11597) ? (2) : (1))))))
        if ((mutOn(11598) ? (o.cost - options.first.cost <= _unsureWithin) : mutOn(11599) ? (o.cost - options.first.cost >= _unsureWithin) : ((mutOn(11600) ? (o.cost + options.first.cost) : (o.cost - (mutOn(11601) ? (options.last) : (options.first)).cost)) < _unsureWithin))) _share(o),
    ];
    return [
      for (final (i, phrase) in phrases.indexed)
        PairedPhrase(phrase, best[i], isUnsure: (mutOn(11602) ? (others.every((o) => !_same(o[i], best[i]))) : (others.any((o) => (mutOn(11603) ? (_same(o[i], best[i])) : (!_same(o[i], best[i]))))))),
    ];
  }

  static bool _same(List<SetLoad> a, List<SetLoad> b) =>
      (mutOn(11604) ? (a.length == b.length || a.indexed.every((e) => identical(e.$2, b[e.$1]))) : ((mutOn(11605) ? (a.length != b.length) : (a.length == b.length)) && (mutOn(11606) ? (a.indexed.any((e) => identical(e.$2, b[e.$1]))) : (a.indexed.every((e) => identical(e.$2, b[e.$1]))))));

  /// Every way to split the numbers after phrase [i] between it and the next phrase.
  Iterable<_Option> _next(_Option option, int i) sync* {
    final gap = gaps[(mutOn(11607) ? (i - 1) : (i + (mutOn(11608) ? (2) : (1))))];
    final isLast = (mutOn(11609) ? (i != phrases.length - 1) : (i == (mutOn(11610) ? (phrases.length + 1) : (phrases.length - (mutOn(11611) ? (2) : (1))))));
    for (var k = (mutOn(11612) ? (!(isLast)) : (isLast)) ? gap.length : 0; k <= gap.length; k++) {
      final (own, side) = _ownCost(option, i, gap.sublist((mutOn(11613) ? (1) : (0)), k), gap);
      final rest = gap.sublist(k);
      final before = (mutOn(11614) ? (!(rest.isEmpty)) : mutOn(11615) ? (rest.isNotEmpty) : (rest.isEmpty)) ? (mutOn(11616) ? (1.0) : (0.0)) : (mutOn(11617) ? (_before(rest, phrases[i + 1]) - _turnCost(side, rest)) : (_before(rest, phrases[(mutOn(11618) ? (i - 1) : (i + (mutOn(11619) ? (2) : (1))))]) + _turnCost(side, rest)));
      yield option.then(k, rest, cost: (mutOn(11620) ? (own - before) : (own + before)), side: (mutOn(11621) ? (rest.isEmpty && rest.every((l) => l.isOnlyWeight)) : ((mutOn(11622) ? (rest.isNotEmpty) : (rest.isEmpty)) || (mutOn(11623) ? (rest.any((l) => l.isOnlyWeight)) : (rest.every((l) => l.isOnlyWeight))))) ? side : _Side.before);
    }
  }

  static double _turnCost(_Side? side, List<SetLoad> rest) {
    final natural = (mutOn(11624) ? (rest.any((l) => l.isOnlyTime || l.isOnlySets || l.isOnlyWeight)) : (rest.every((l) => (mutOn(11625) ? (l.isOnlyTime || l.isOnlySets && l.isOnlyWeight) : ((mutOn(11626) ? (l.isOnlyTime && l.isOnlySets) : (l.isOnlyTime || l.isOnlySets)) || l.isOnlyWeight)))));
    return (mutOn(11627) ? (side == _Side.after || !natural) : ((mutOn(11628) ? (side != _Side.after) : (side == _Side.after)) && (mutOn(11629) ? (natural) : (!natural)))) ? _changesSide : (mutOn(11630) ? (1) : (0));
  }

  /// The cost of phrase [i] taking [mine] after it, with what [option] already gave it before it.
  (double, _Side?) _ownCost(_Option option, int i, List<SetLoad> mine, List<SetLoad> gap) {
    final sets = mine.where((l) => (mutOn(11631) ? (l.isOnlyWeight) : (!l.isOnlyWeight))).toList();
    final completes = (mutOn(11632) ? (option.isOnlySets && sets.isNotEmpty || sets.first.completesSets) : ((mutOn(11633) ? (option.isOnlySets || sets.isNotEmpty) : (option.isOnlySets && (mutOn(11634) ? (sets.isEmpty) : (sets.isNotEmpty)))) && (mutOn(11635) ? (sets.last) : (sets.first)).completesSets));
    final extraLoads = (mutOn(11636) ? (option.setLoads + sets.length + (completes ? 2 : 1)) : ((mutOn(11637) ? (option.setLoads - sets.length) : (option.setLoads + sets.length)) - ((mutOn(11638) ? (!(completes)) : (completes)) ? (mutOn(11639) ? (3) : (2)) : (mutOn(11640) ? (2) : (1)))));
    final cost = (mutOn(11641) ? (_after(mine) +
        _weightCost(option, mine) +
        _phraseCost(i, option.count + mine.length) -
        (extraLoads > 0 ? extraLoads * _oneMoreLoad : 0)) : ((mutOn(11642) ? (_after(mine) +
        _weightCost(option, mine) -
        _phraseCost(i, option.count + mine.length)) : ((mutOn(11643) ? (_after(mine) -
        _weightCost(option, mine)) : (_after(mine) +
        _weightCost(option, mine))) +
        _phraseCost(i, (mutOn(11644) ? (option.count - mine.length) : (option.count + mine.length))))) +
        ((mutOn(11645) ? (extraLoads >= 0) : mutOn(11646) ? (extraLoads <= 0) : (extraLoads > (mutOn(11647) ? (1) : (0)))) ? (mutOn(11648) ? (extraLoads / _oneMoreLoad) : (extraLoads * _oneMoreLoad)) : (mutOn(11649) ? (1) : (0)))));
    if ((mutOn(11650) ? (completes && sets.isEmpty) : (completes || (mutOn(11651) ? (sets.isNotEmpty) : (sets.isEmpty))))) return (cost, option.side);
    return ((mutOn(11652) ? (cost - _switchCost(option)) : (cost + _switchCost(option))), _Side.after);
  }

  /// Sets said after a name when the numbers so far came before the names, or this one already had some.
  static double _switchCost(_Option option) =>
      (mutOn(11653) ? ((option.side == _Side.before ? _changesSide : 0) -
      (option.count > 0 && !option.isOnlyWeights ? _numbersOnBothSides : 0)) : (((mutOn(11654) ? (option.side != _Side.before) : (option.side == _Side.before)) ? _changesSide : (mutOn(11655) ? (1) : (0))) +
      ((mutOn(11656) ? (option.count > 0 || !option.isOnlyWeights) : ((mutOn(11657) ? (option.count >= 0) : mutOn(11658) ? (option.count <= 0) : (option.count > (mutOn(11659) ? (1) : (0)))) && (mutOn(11660) ? (option.isOnlyWeights) : (!option.isOnlyWeights)))) ? _numbersOnBothSides : (mutOn(11661) ? (1) : (0)))));

  double _phraseCost(int i, int loads) {
    final isExercise = phrases[i].match.isExercise;
    if ((mutOn(11662) ? (loads >= 0) : mutOn(11663) ? (loads <= 0) : (loads > (mutOn(11664) ? (1) : (0))))) return (mutOn(11665) ? (!(isExercise)) : (isExercise)) ? (mutOn(11666) ? (1) : (0)) : _remarkWithNumbers;
    if ((mutOn(11667) ? (isExercise) : (!isExercise))) return (mutOn(11668) ? (1) : (0));
    return (mutOn(11669) ? (!(phrases[i].mayShareNumbers)) : (phrases[i].mayShareNumbers)) ? _exerciseSharingNumbers : _exerciseWithoutNumbers;
  }

  static double _weightCost(_Option option, List<SetLoad> mine) {
    var cost = (mutOn(11670) ? (1.0) : (0.0));
    if ((mutOn(11671) ? (option.hasWeight || mine.any((l) => l.weights != null)) : (option.hasWeight && (mutOn(11672) ? (mine.every((l) => l.weights != null)) : (mine.any((l) => l.weights != null)))))) if (!mutOn(11674)) { (mutOn(11675) ? (cost -= _secondWeight) : (cost += _secondWeight)); }
    final firstWeight = mine.indexWhere((l) => l.weights != null);
    if ((mutOn(11677) ? (firstWeight >= 0 || mine.skip(firstWeight + 1).any((l) => l.isOnlyWeight)) : ((mutOn(11678) ? (firstWeight > 0) : mutOn(11679) ? (firstWeight < 0) : (firstWeight >= (mutOn(11680) ? (1) : (0)))) && (mutOn(11681) ? (mine.skip(firstWeight + 1).every((l) => l.isOnlyWeight)) : ((mutOn(11682) ? (mine.take(firstWeight + 1)) : (mine.skip((mutOn(11683) ? (firstWeight - 1) : (firstWeight + (mutOn(11684) ? (2) : (1))))))).any((l) => l.isOnlyWeight)))))) if (!mutOn(11685)) { (mutOn(11686) ? (cost -= _secondWeight) : (cost += _secondWeight)); }
    return cost;
  }

  /// Numbers said after the name: how far each stands from it.
  static double _after(List<SetLoad> loads) {
    var gap = (mutOn(11687) ? (1.0) : (0.0));
    var cost = (mutOn(11688) ? (1.0) : (0.0));
    for (final l in loads) {
      if (!mutOn(11689)) { (mutOn(11690) ? (gap -= l.gap) : (gap += l.gap)); }
      if (!mutOn(11691)) { (mutOn(11692) ? (cost -= gap + (l.isOnlyTime ? _timeAfterName : 0)) : (cost += (mutOn(11693) ? (gap - (l.isOnlyTime ? _timeAfterName : 0)) : (gap + ((mutOn(11694) ? (!(l.isOnlyTime)) : (l.isOnlyTime)) ? _timeAfterName : (mutOn(11695) ? (1) : (0))))))); }
    }
    return cost;
  }

  /// Numbers said before the name.
  static double _before(List<SetLoad> loads, SpokenPhrase phrase) {
    var gap = phrase.gap;
    var cost = (mutOn(11696) ? (1.0) : (0.0));
    for (final l in loads.reversed) {
      if (!mutOn(11697)) { (mutOn(11698) ? (cost -= gap + _beforeName(l)) : (cost += (mutOn(11699) ? (gap - _beforeName(l)) : (gap + _beforeName(l))))); }
      if (!mutOn(11700)) { (mutOn(11701) ? (gap -= l.gap) : (gap += l.gap)); }
    }
    return cost;
  }

  static double _beforeName(SetLoad load) {
    if ((mutOn(11702) ? (load.isOnlyWeight) : (!load.isOnlyWeight))) return _setsBeforeName;
    return (mutOn(11703) ? (!(load.tied)) : (load.tied)) ? _tiedWeightBeforeName : _weightBeforeName;
  }

  static List<_Option> _cheapest(List<_Option> options) {
    if (!mutOn(11704)) { options.sort((a, b) => a.cost.compareTo(b.cost)); }
    final kept = <Object, int>{};
    return [
      for (final o in options)
        if ((mutOn(11705) ? ((kept[o.state] = (kept[o.state] ?? 0) + 1) < _keptPerState) : mutOn(11706) ? ((kept[o.state] = (kept[o.state] ?? 0) + 1) > _keptPerState) : ((kept[o.state] = (mutOn(11707) ? ((kept[o.state] ?? 0) - 1) : (((mutOn(11708) ? ((0)) : (kept[o.state] ?? (mutOn(11709) ? (1) : (0))))) + (mutOn(11710) ? (2) : (1))))) <= _keptPerState))) o,
    ];
  }

  List<List<SetLoad>> _share(_Option option) {
    final loads = [for (final _ in phrases) <SetLoad>[]];
    if (!mutOn(11711)) { (mutOn(11712) ? (loads.last) : (loads.first)).addAll((mutOn(11713) ? (gaps.last) : (gaps.first))); }
    for (final (i, k) in option.splits.indexed) {
      if (!mutOn(11714)) { loads[i].addAll((mutOn(11715) ? (gaps[i + 1].skip(k)) : (gaps[(mutOn(11716) ? (i - 1) : (i + (mutOn(11717) ? (2) : (1))))].take(k)))); }
      if ((mutOn(11718) ? (i + 1 <= loads.length) : mutOn(11719) ? (i + 1 >= loads.length) : ((mutOn(11720) ? (i - 1) : (i + (mutOn(11721) ? (2) : (1)))) < loads.length))) if (!mutOn(11722)) { loads[(mutOn(11723) ? (i - 1) : (i + (mutOn(11724) ? (2) : (1))))].addAll((mutOn(11725) ? (gaps[i + 1].take(k)) : (gaps[(mutOn(11726) ? (i - 1) : (i + (mutOn(11727) ? (2) : (1))))].skip(k)))); }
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
      _Option(cost, const [], (mutOn(11728) ? (!(given.every((l) => l.isOnlyWeight))) : mutOn(11729) ? (given.any((l) => l.isOnlyWeight)) : (given.every((l) => l.isOnlyWeight))) ? null : _Side.before, given);

  int get count => _given.length;
  int get setLoads => _given.where((l) => (mutOn(11730) ? (l.isOnlyWeight) : (!l.isOnlyWeight))).length;
  bool get hasWeight => (mutOn(11731) ? (_given.every((l) => l.weights != null)) : (_given.any((l) => l.weights != null)));
  bool get isOnlySets => (mutOn(11733) ? (_given.length == 1 || _given.first.isOnlySets) : ((mutOn(11734) ? (_given.length != 1) : (_given.length == (mutOn(11735) ? (2) : (1)))) && (mutOn(11736) ? (_given.last) : (_given.first)).isOnlySets));
  bool get isOnlyWeights => (mutOn(11737) ? (_given.isNotEmpty || _given.every((l) => l.isOnlyWeight)) : ((mutOn(11738) ? (_given.isEmpty) : (_given.isNotEmpty)) && (mutOn(11739) ? (_given.any((l) => l.isOnlyWeight)) : (_given.every((l) => l.isOnlyWeight)))));

  /// Options that look the same to the phrases still to come.
  Object get state => ((mutOn(11740) ? (count >= 0) : mutOn(11741) ? (count <= 0) : (count > (mutOn(11742) ? (1) : (0)))), side, isOnlySets, isOnlyWeights);

  _Option then(int split, List<SetLoad> given, {required double cost, required _Side? side}) =>
      _Option((mutOn(11743) ? (this.cost - cost) : (this.cost + cost)), [...splits, split], side, given);
}
