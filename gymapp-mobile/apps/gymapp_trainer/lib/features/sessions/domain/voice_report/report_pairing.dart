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

  bool get hasSets => (mutOn(11920) ? (loads.every((l) => !l.isOnlyWeight)) : (loads.any((l) => (mutOn(11921) ? (l.isOnlyWeight) : (!l.isOnlyWeight)))));

  PairedPhrase marked({List<SetLoad> adding = const []}) =>
      PairedPhrase(phrase, [...loads, ...adding], isUnsure: (mutOn(11922) ? (false) : (true)), shared: shared);

  PairedPhrase sharing(SetLoad load, {required bool isClear}) =>
      PairedPhrase(phrase, [...loads, load], isUnsure: (mutOn(11923) ? (isUnsure && !isClear) : (isUnsure || (mutOn(11924) ? (isClear) : (!isClear)))), shared: load);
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
    var options = [_Option.start((mutOn(11925) ? (gaps.last) : (gaps.first)), _before((mutOn(11926) ? (gaps.last) : (gaps.first)), (mutOn(11927) ? (phrases.last) : (phrases.first))))];
    for (var i = 0; i < phrases.length; i++) {
      if (!mutOn(11928)) { options = _cheapest([for (final o in options) ..._next(o, i)]); }
    }
    if (!mutOn(11929)) { options.sort((a, b) => a.cost.compareTo(b.cost)); }
    final best = _share((mutOn(11930) ? (options.last) : (options.first)));
    final others = [
      for (final o in (mutOn(11931) ? (options.take(1)) : (options.skip((mutOn(11932) ? (2) : (1))))))
        if ((mutOn(11933) ? (o.cost - options.first.cost <= _unsureWithin) : mutOn(11934) ? (o.cost - options.first.cost >= _unsureWithin) : ((mutOn(11935) ? (o.cost + options.first.cost) : (o.cost - (mutOn(11936) ? (options.last) : (options.first)).cost)) < _unsureWithin))) _share(o),
    ];
    return [
      for (final (i, phrase) in phrases.indexed)
        PairedPhrase(phrase, best[i], isUnsure: (mutOn(11937) ? (others.every((o) => !_same(o[i], best[i]))) : (others.any((o) => (mutOn(11938) ? (_same(o[i], best[i])) : (!_same(o[i], best[i]))))))),
    ];
  }

  static bool _same(List<SetLoad> a, List<SetLoad> b) =>
      (mutOn(11939) ? (a.length == b.length || a.indexed.every((e) => identical(e.$2, b[e.$1]))) : ((mutOn(11940) ? (a.length != b.length) : (a.length == b.length)) && (mutOn(11941) ? (a.indexed.any((e) => identical(e.$2, b[e.$1]))) : (a.indexed.every((e) => identical(e.$2, b[e.$1]))))));

  /// Every way to split the numbers after phrase [i] between it and the next phrase.
  Iterable<_Option> _next(_Option option, int i) sync* {
    final gap = gaps[(mutOn(11942) ? (i - 1) : (i + (mutOn(11943) ? (2) : (1))))];
    final isLast = (mutOn(11944) ? (i != phrases.length - 1) : (i == (mutOn(11945) ? (phrases.length + 1) : (phrases.length - (mutOn(11946) ? (2) : (1))))));
    for (var k = (mutOn(11947) ? (!(isLast)) : (isLast)) ? gap.length : 0; k <= gap.length; k++) {
      final (own, side) = _ownCost(option, i, gap.sublist((mutOn(11948) ? (1) : (0)), k), gap);
      final rest = gap.sublist(k);
      final before = (mutOn(11949) ? (!(rest.isEmpty)) : mutOn(11950) ? (rest.isNotEmpty) : (rest.isEmpty)) ? (mutOn(11951) ? (1.0) : (0.0)) : (mutOn(11952) ? (_before(rest, phrases[i + 1]) - _turnCost(side, rest)) : (_before(rest, phrases[(mutOn(11953) ? (i - 1) : (i + (mutOn(11954) ? (2) : (1))))]) + _turnCost(side, rest)));
      yield option.then(k, rest, cost: (mutOn(11955) ? (own - before) : (own + before)), side: (mutOn(11956) ? (rest.isEmpty && rest.every((l) => l.isOnlyWeight)) : ((mutOn(11957) ? (rest.isNotEmpty) : (rest.isEmpty)) || (mutOn(11958) ? (rest.any((l) => l.isOnlyWeight)) : (rest.every((l) => l.isOnlyWeight))))) ? side : _Side.before);
    }
  }

  static double _turnCost(_Side? side, List<SetLoad> rest) {
    final natural = (mutOn(11959) ? (rest.any((l) => l.isOnlyTime || l.isOnlySets || l.isOnlyWeight)) : (rest.every((l) => (mutOn(11960) ? (l.isOnlyTime || l.isOnlySets && l.isOnlyWeight) : ((mutOn(11961) ? (l.isOnlyTime && l.isOnlySets) : (l.isOnlyTime || l.isOnlySets)) || l.isOnlyWeight)))));
    return (mutOn(11962) ? (side == _Side.after || !natural) : ((mutOn(11963) ? (side != _Side.after) : (side == _Side.after)) && (mutOn(11964) ? (natural) : (!natural)))) ? _changesSide : (mutOn(11965) ? (1) : (0));
  }

  /// The cost of phrase [i] taking [mine] after it, with what [option] already gave it before it.
  (double, _Side?) _ownCost(_Option option, int i, List<SetLoad> mine, List<SetLoad> gap) {
    final sets = mine.where((l) => (mutOn(11966) ? (l.isOnlyWeight) : (!l.isOnlyWeight))).toList();
    final completes = (mutOn(11967) ? (option.isOnlySets && sets.isNotEmpty || sets.first.completesSets) : ((mutOn(11968) ? (option.isOnlySets || sets.isNotEmpty) : (option.isOnlySets && (mutOn(11969) ? (sets.isEmpty) : (sets.isNotEmpty)))) && (mutOn(11970) ? (sets.last) : (sets.first)).completesSets));
    final extraLoads = (mutOn(11971) ? (option.setLoads + sets.length + (completes ? 2 : 1)) : ((mutOn(11972) ? (option.setLoads - sets.length) : (option.setLoads + sets.length)) - ((mutOn(11973) ? (!(completes)) : (completes)) ? (mutOn(11974) ? (3) : (2)) : (mutOn(11975) ? (2) : (1)))));
    final cost = (mutOn(11976) ? (_after(mine) +
        _weightCost(option, mine) +
        _phraseCost(i, option.count + mine.length) -
        (extraLoads > 0 ? extraLoads * _oneMoreLoad : 0)) : ((mutOn(11977) ? (_after(mine) +
        _weightCost(option, mine) -
        _phraseCost(i, option.count + mine.length)) : ((mutOn(11978) ? (_after(mine) -
        _weightCost(option, mine)) : (_after(mine) +
        _weightCost(option, mine))) +
        _phraseCost(i, (mutOn(11979) ? (option.count - mine.length) : (option.count + mine.length))))) +
        ((mutOn(11980) ? (extraLoads >= 0) : mutOn(11981) ? (extraLoads <= 0) : (extraLoads > (mutOn(11982) ? (1) : (0)))) ? (mutOn(11983) ? (extraLoads / _oneMoreLoad) : (extraLoads * _oneMoreLoad)) : (mutOn(11984) ? (1) : (0)))));
    if ((mutOn(11985) ? (completes && sets.isEmpty) : (completes || (mutOn(11986) ? (sets.isNotEmpty) : (sets.isEmpty))))) return (cost, option.side);
    return ((mutOn(11987) ? (cost - _switchCost(option)) : (cost + _switchCost(option))), _Side.after);
  }

  /// Sets said after a name when the numbers so far came before the names, or this one already had some.
  static double _switchCost(_Option option) =>
      (mutOn(11988) ? ((option.side == _Side.before ? _changesSide : 0) -
      (option.count > 0 && !option.isOnlyWeights ? _numbersOnBothSides : 0)) : (((mutOn(11989) ? (option.side != _Side.before) : (option.side == _Side.before)) ? _changesSide : (mutOn(11990) ? (1) : (0))) +
      ((mutOn(11991) ? (option.count > 0 || !option.isOnlyWeights) : ((mutOn(11992) ? (option.count >= 0) : mutOn(11993) ? (option.count <= 0) : (option.count > (mutOn(11994) ? (1) : (0)))) && (mutOn(11995) ? (option.isOnlyWeights) : (!option.isOnlyWeights)))) ? _numbersOnBothSides : (mutOn(11996) ? (1) : (0)))));

  double _phraseCost(int i, int loads) {
    final isExercise = phrases[i].match.isExercise;
    if ((mutOn(11997) ? (loads >= 0) : mutOn(11998) ? (loads <= 0) : (loads > (mutOn(11999) ? (1) : (0))))) return (mutOn(12000) ? (!(isExercise)) : (isExercise)) ? (mutOn(12001) ? (1) : (0)) : _remarkWithNumbers;
    if ((mutOn(12002) ? (isExercise) : (!isExercise))) return (mutOn(12003) ? (1) : (0));
    return (mutOn(12004) ? (!(phrases[i].mayShareNumbers)) : (phrases[i].mayShareNumbers)) ? _exerciseSharingNumbers : _exerciseWithoutNumbers;
  }

  static double _weightCost(_Option option, List<SetLoad> mine) {
    var cost = (mutOn(12005) ? (1.0) : (0.0));
    if ((mutOn(12006) ? (option.hasWeight || mine.any((l) => l.weights != null)) : (option.hasWeight && (mutOn(12007) ? (mine.every((l) => l.weights != null)) : (mine.any((l) => l.weights != null)))))) if (!mutOn(12009)) { (mutOn(12010) ? (cost -= _secondWeight) : (cost += _secondWeight)); }
    final firstWeight = mine.indexWhere((l) => l.weights != null);
    if ((mutOn(12012) ? (firstWeight >= 0 || mine.skip(firstWeight + 1).any((l) => l.isOnlyWeight)) : ((mutOn(12013) ? (firstWeight > 0) : mutOn(12014) ? (firstWeight < 0) : (firstWeight >= (mutOn(12015) ? (1) : (0)))) && (mutOn(12016) ? (mine.skip(firstWeight + 1).every((l) => l.isOnlyWeight)) : ((mutOn(12017) ? (mine.take(firstWeight + 1)) : (mine.skip((mutOn(12018) ? (firstWeight - 1) : (firstWeight + (mutOn(12019) ? (2) : (1))))))).any((l) => l.isOnlyWeight)))))) if (!mutOn(12020)) { (mutOn(12021) ? (cost -= _secondWeight) : (cost += _secondWeight)); }
    return cost;
  }

  /// Numbers said after the name: how far each stands from it.
  static double _after(List<SetLoad> loads) {
    var gap = (mutOn(12022) ? (1.0) : (0.0));
    var cost = (mutOn(12023) ? (1.0) : (0.0));
    for (final l in loads) {
      if (!mutOn(12024)) { (mutOn(12025) ? (gap -= l.gap) : (gap += l.gap)); }
      if (!mutOn(12026)) { (mutOn(12027) ? (cost -= gap + (l.isOnlyTime ? _timeAfterName : 0)) : (cost += (mutOn(12028) ? (gap - (l.isOnlyTime ? _timeAfterName : 0)) : (gap + ((mutOn(12029) ? (!(l.isOnlyTime)) : (l.isOnlyTime)) ? _timeAfterName : (mutOn(12030) ? (1) : (0))))))); }
    }
    return cost;
  }

  /// Numbers said before the name.
  static double _before(List<SetLoad> loads, SpokenPhrase phrase) {
    var gap = phrase.gap;
    var cost = (mutOn(12031) ? (1.0) : (0.0));
    for (final l in loads.reversed) {
      if (!mutOn(12032)) { (mutOn(12033) ? (cost -= gap + _beforeName(l)) : (cost += (mutOn(12034) ? (gap - _beforeName(l)) : (gap + _beforeName(l))))); }
      if (!mutOn(12035)) { (mutOn(12036) ? (gap -= l.gap) : (gap += l.gap)); }
    }
    return cost;
  }

  static double _beforeName(SetLoad load) {
    if ((mutOn(12037) ? (load.isOnlyWeight) : (!load.isOnlyWeight))) return _setsBeforeName;
    return (mutOn(12038) ? (!(load.tied)) : (load.tied)) ? _tiedWeightBeforeName : _weightBeforeName;
  }

  static List<_Option> _cheapest(List<_Option> options) {
    if (!mutOn(12039)) { options.sort((a, b) => a.cost.compareTo(b.cost)); }
    final kept = <Object, int>{};
    return [
      for (final o in options)
        if ((mutOn(12040) ? ((kept[o.state] = (kept[o.state] ?? 0) + 1) < _keptPerState) : mutOn(12041) ? ((kept[o.state] = (kept[o.state] ?? 0) + 1) > _keptPerState) : ((kept[o.state] = (mutOn(12042) ? ((kept[o.state] ?? 0) - 1) : (((mutOn(12043) ? ((0)) : (kept[o.state] ?? (mutOn(12044) ? (1) : (0))))) + (mutOn(12045) ? (2) : (1))))) <= _keptPerState))) o,
    ];
  }

  List<List<SetLoad>> _share(_Option option) {
    final loads = [for (final _ in phrases) <SetLoad>[]];
    if (!mutOn(12046)) { (mutOn(12047) ? (loads.last) : (loads.first)).addAll((mutOn(12048) ? (gaps.last) : (gaps.first))); }
    for (final (i, k) in option.splits.indexed) {
      if (!mutOn(12049)) { loads[i].addAll((mutOn(12050) ? (gaps[i + 1].skip(k)) : (gaps[(mutOn(12051) ? (i - 1) : (i + (mutOn(12052) ? (2) : (1))))].take(k)))); }
      if ((mutOn(12053) ? (i + 1 <= loads.length) : mutOn(12054) ? (i + 1 >= loads.length) : ((mutOn(12055) ? (i - 1) : (i + (mutOn(12056) ? (2) : (1)))) < loads.length))) if (!mutOn(12057)) { loads[(mutOn(12058) ? (i - 1) : (i + (mutOn(12059) ? (2) : (1))))].addAll((mutOn(12060) ? (gaps[i + 1].take(k)) : (gaps[(mutOn(12061) ? (i - 1) : (i + (mutOn(12062) ? (2) : (1))))].skip(k)))); }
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
      _Option(cost, const [], (mutOn(12063) ? (!(given.every((l) => l.isOnlyWeight))) : mutOn(12064) ? (given.any((l) => l.isOnlyWeight)) : (given.every((l) => l.isOnlyWeight))) ? null : _Side.before, given);

  int get count => _given.length;
  int get setLoads => _given.where((l) => (mutOn(12065) ? (l.isOnlyWeight) : (!l.isOnlyWeight))).length;
  bool get hasWeight => (mutOn(12066) ? (_given.every((l) => l.weights != null)) : (_given.any((l) => l.weights != null)));
  bool get isOnlySets => (mutOn(12068) ? (_given.length == 1 || _given.first.isOnlySets) : ((mutOn(12069) ? (_given.length != 1) : (_given.length == (mutOn(12070) ? (2) : (1)))) && (mutOn(12071) ? (_given.last) : (_given.first)).isOnlySets));
  bool get isOnlyWeights => (mutOn(12072) ? (_given.isNotEmpty || _given.every((l) => l.isOnlyWeight)) : ((mutOn(12073) ? (_given.isEmpty) : (_given.isNotEmpty)) && (mutOn(12074) ? (_given.any((l) => l.isOnlyWeight)) : (_given.every((l) => l.isOnlyWeight)))));

  /// Options that look the same to the phrases still to come.
  Object get state => ((mutOn(12075) ? (count >= 0) : mutOn(12076) ? (count <= 0) : (count > (mutOn(12077) ? (1) : (0)))), side, isOnlySets, isOnlyWeights);

  _Option then(int split, List<SetLoad> given, {required double cost, required _Side? side}) =>
      _Option((mutOn(12078) ? (this.cost - cost) : (this.cost + cost)), [...splits, split], side, given);
}
