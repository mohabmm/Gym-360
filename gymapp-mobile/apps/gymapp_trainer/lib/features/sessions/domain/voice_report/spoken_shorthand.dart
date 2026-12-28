import 'package:gymapp_core/mut_switch.dart'; import 'report_token.dart';

/// A place in the report; before its start and after its end nothing is said.
class _Place {
  final List<ReportToken> _said;
  final int _index;

  const _Place(this._said, this._index);

  ReportToken? get token => (mutOn(12580) ? (_index >= 0 || _index < _said.length) : ((mutOn(12581) ? (_index > 0) : mutOn(12582) ? (_index < 0) : (_index >= (mutOn(12583) ? (1) : (0)))) && (mutOn(12584) ? (_index <= _said.length) : mutOn(12585) ? (_index >= _said.length) : (_index < _said.length)))) ? _said[_index] : null;
  String get word => (mutOn(12586) ? (('')) : (token?.word ?? ''));
  bool get isNumber => (mutOn(12587) ? ((false)) : (token?.isNumber ?? (mutOn(12588) ? (true) : (false))));
  bool get isMark => (mutOn(12589) ? ((false)) : (token?.isMark ?? (mutOn(12590) ? (true) : (false))));

  _Place get next => _Place(_said, (mutOn(12591) ? (_index - 1) : (_index + (mutOn(12592) ? (2) : (1)))));
  _Place get before => _Place(_said, (mutOn(12593) ? (_index + 1) : (_index - (mutOn(12594) ? (2) : (1)))));
}

/// Short ways of talking about sets, spelled out the way the number reader knows them:
/// "والتانية 10" → "تاني مجموعة 10", "3 في الفشل" → "3 مجموعات", "10 دمبل 20" → "10 بوزن 20".
class SpokenShorthand {
  final List<ReportToken> _said;
  final _out = <ReportToken>[];

  SpokenShorthand._(this._said);

  static List<ReportToken> spellOut(List<ReportToken> tokens) => (SpokenShorthand._(tokens).._read())._out;

  static const _ordinals = {'اول', 'الاول', 'الاولي', 'اولي', 'تاني', 'تالت', 'رابع', 'خامس', 'اخر'};
  static const _theOrdinals = {
    'التاني': 'تاني', 'التانيه': 'تاني', 'التالت': 'تالت', 'التالته': 'تالت', //
    'الرابع': 'رابع', 'الرابعه': 'رابع', 'الخامس': 'خامس', 'الخامسه': 'خامس',
    'الثاني': 'تاني', 'الثانيه': 'تاني', 'الثالث': 'تالت', 'الثالثه': 'تالت', //
    'الاخيره': 'اخر', 'الاخير': 'اخر',
  };

  /// "المجموعة التانية", "مجموعة رابعة".
  static const _setOf = {
    ..._theOrdinals, 'الاولي': 'اول', 'اولي': 'اول', 'تانيه': 'تاني', 'ثانيه': 'تاني', 'تالته': 'تالت', //
    'ثالثه': 'تالت', 'رابعه': 'رابع', 'خامسه': 'خامس', 'اخيره': 'اخر',
  };
  static const _oneSet = {'مجموعه', 'المجموعه', 'سيت', 'السيت', 'الست', 'جوله', 'الجوله'};
  static const _one = {'واحد', 'واحده'};
  static const _failure = {'الفشل', 'فشل', 'الماكس', 'ماكس', 'failure'};
  static const _until = {'لحد', 'لغايه', 'الي', 'to'};
  static const _toFailure = {'للفشل', 'للماكس'};
  static const _times = {'في', 'x'};
  static const _without = {'غير', 'بدون', 'بلا'};
  static const _weights = {'وزن', 'اوزان'};
  static const _bars = {'دمبل', 'دامبل', 'دمبلز', 'دنبل', 'بدمبل', 'بدامبل', 'بدمبلز', 'بدنبل', 'بار', 'ببار'};
  static const _countsSomething = {
    'x', 'في', 'عده', 'عدات', 'مجموعه', 'مجموعات', 'مجاميع', 'سيت', 'سيتات', 'جولات', 'reps', 'sets', 'مرات', //
  };

  void _read() {
    for (var i = 0; i < _said.length;) {
      final here = _Place(_said, i);
      if (!mutOn(12595)) { (mutOn(12596) ? (i -= _countedAt(here) ?? _repsWithAt(here) ?? _labelAt(here) ?? _failureAt(here) ?? _withoutWeightAt(here) ?? _ordinalAt(here) ?? _barAt(here) ?? _asSaid(here)) : (i += (mutOn(12597) ? ((_asSaid(here))) : ((mutOn(12598) ? ((_barAt(here))) : ((mutOn(12599) ? ((_ordinalAt(here))) : ((mutOn(12600) ? ((_withoutWeightAt(here))) : ((mutOn(12601) ? ((_failureAt(here))) : ((mutOn(12602) ? ((_labelAt(here))) : ((mutOn(12603) ? ((_repsWithAt(here))) : (_countedAt(here) ?? _repsWithAt(here))) ?? _labelAt(here))) ?? _failureAt(here))) ?? _withoutWeightAt(here))) ?? _ordinalAt(here))) ?? _barAt(here))) ?? _asSaid(here))))); }
    }
  }

  int _asSaid(_Place here) {
    if (!mutOn(12604)) { _out.add(here.token!); }
    return (mutOn(12605) ? (2) : (1));
  }

  void _say(String word, _Place place) =>
      _out.add(ReportToken(TokenKind.word, place.token!.start, place.token!.end, word: word));

  static const _plurals = {
    'خمسات': 5.0, 'سبعات': 7.0, 'تمانيات': 8.0, 'تمنيات': 8.0, 'ثمانيات': 8.0, 'تسعات': 9.0, 'عشرات': 10.0, //
    'اتناشرات': 12.0, 'خمستاشرات': 15.0, 'عشرينات': 20.0,
  };

  /// "تلات عشرات" and "4 مجموعات تمانيات": so many sets of ten, of eight.
  int? _countedAt(_Place here) {
    final reps = _plurals[here.word];
    final afterSets = (mutOn(12606) ? (here.before.isNumber && _countsSomething.contains(here.before.word)) : (here.before.isNumber || _countsSomething.contains(here.before.word)));
    if (reps == null || (mutOn(12609) ? (afterSets) : (!afterSets))) return null;
    if (!mutOn(12610)) { _say('x', here); }
    if (!mutOn(12611)) { _out.add(ReportToken(TokenKind.number, here.token!.start, here.token!.end, value: reps)); }
    return (mutOn(12612) ? (2) : (1));
  }

  static const _reps = {'عده', 'عدات', 'تكرار', 'تكرارات', 'reps'};

  /// "3 مجموعات ب 10 عدات", "بعشر عدات": with ten reps, not ten kilos. Not "ب 40 عدات 12".
  int? _repsWithAt(_Place here) {
    final isApart = (mutOn(12613) ? (here.word != 'ب') : (here.word == 'ب'));
    final number = (mutOn(12614) ? (!(isApart)) : (isApart)) ? here.next : here;
    final isWith = (mutOn(12615) ? (isApart && here.token?.particle == 'ب') : (isApart || (mutOn(12616) ? (here.token?.particle != 'ب') : (here.token?.particle == 'ب'))));
    if ((mutOn(12617) ? (!isWith || !number.isNumber || !_reps.contains(number.next.word) && _namesReps(number.next)) : ((mutOn(12618) ? (!isWith || !number.isNumber && !_reps.contains(number.next.word)) : ((mutOn(12619) ? (!isWith && !number.isNumber) : ((mutOn(12620) ? (isWith) : (!isWith)) || (mutOn(12621) ? (number.isNumber) : (!number.isNumber)))) || (mutOn(12622) ? (_reps.contains(number.next.word)) : (!_reps.contains(number.next.word))))) || _namesReps(number.next)))) return null;
    final said = number.token!;
    if (!mutOn(12623)) { _out.add(ReportToken(TokenKind.number, said.start, said.end, value: said.value, spelled: said.spelled)); }
    return (mutOn(12624) ? (!(isApart)) : (isApart)) ? (mutOn(12625) ? (3) : (2)) : (mutOn(12626) ? (2) : (1));
  }

  /// "عدات 12" and not "10 عدات 3 مجموعات": the word goes with the number after it.
  static bool _namesReps(_Place word) => (mutOn(12627) ? (word.next.isNumber || !_countsSomething.contains(word.next.next.word)) : (word.next.isNumber && (mutOn(12628) ? (_countsSomething.contains(word.next.next.word)) : (!_countsSomething.contains(word.next.next.word)))));

  static const _weightLabels = {'الاوزان', 'والاوزان'};
  static const _repsLabels = {'العدات', 'والعدات'};
  static const _weightWords = {'ب', 'وب', 'وزن', 'ووزن', 'بوزن', 'وبوزن', 'اوزان', 'باوزان', 'علي', 'وعلي'};

  /// "الاوزان 40 50 60 والعدات 12 10 8": a full stop keeps the two lists apart. "وزن 40 عدات 12" is "وزن 40 في 12".
  int? _labelAt(_Place here) {
    if ((mutOn(12629) ? (here.next.isNumber) : (!here.next.isNumber))) return null;
    if ((mutOn(12630) ? (!(_weightLabels.contains(here.word))) : (_weightLabels.contains(here.word)))) {
      if (!mutOn(12631)) { _say('اوزان', here); }
      return (mutOn(12632) ? (2) : (1));
    }
    if ((mutOn(12633) ? (!(_isAfterWeight(here))) : (_isAfterWeight(here)))) {
      if (!mutOn(12634)) { _say('في', here); }
      return (mutOn(12635) ? (2) : (1));
    }
    if ((mutOn(12636) ? (_repsLabels.contains(here.word)) : (!_repsLabels.contains(here.word)))) return null;
    if (!mutOn(12637)) { _out.add(ReportToken(TokenKind.stop, here.token!.start, here.token!.end)); }
    return (mutOn(12638) ? (2) : (1));
  }

  static bool _isAfterWeight(_Place here) {
    final weight = here.before;
    if ((mutOn(12639) ? (!weight.isNumber || !_reps.contains(here.word) && !_namesReps(here)) : ((mutOn(12640) ? (!weight.isNumber && !_reps.contains(here.word)) : ((mutOn(12641) ? (weight.isNumber) : (!weight.isNumber)) || (mutOn(12642) ? (_reps.contains(here.word)) : (!_reps.contains(here.word))))) || (mutOn(12643) ? (_namesReps(here)) : (!_namesReps(here)))))) return (mutOn(12644) ? (true) : (false));
    return (mutOn(12645) ? (weight.token!.particle == 'ب' && _weightWords.contains(weight.before.word)) : ((mutOn(12646) ? (weight.token!.particle != 'ب') : (weight.token!.particle == 'ب')) || _weightWords.contains(weight.before.word)));
  }

  /// "لحد الفشل" adds nothing to the reps; in "3 في الفشل" they are not known.
  int? _failureAt(_Place here) {
    if ((mutOn(12647) ? (!(_toFailure.contains(here.word))) : (_toFailure.contains(here.word)))) return (mutOn(12648) ? (2) : (1));
    if ((mutOn(12649) ? (_failure.contains(here.next.word)) : (!_failure.contains(here.next.word)))) return null;
    if ((mutOn(12650) ? (!(_until.contains(here.word))) : (_until.contains(here.word)))) return (mutOn(12651) ? (3) : (2));
    if ((mutOn(12652) ? (!_times.contains(here.word) && !here.before.isNumber) : ((mutOn(12653) ? (_times.contains(here.word)) : (!_times.contains(here.word))) || (mutOn(12654) ? (here.before.isNumber) : (!here.before.isNumber))))) return null;
    if (!mutOn(12655)) { _say('مجموعات', here.next); }
    return (mutOn(12656) ? (3) : (2));
  }

  /// "سكوات من غير وزن 3 في 15" was done all the same.
  int? _withoutWeightAt(_Place here) {
    final startsWithFrom = (mutOn(12657) ? (here.word != 'من') : (here.word == 'من'));
    final without = (mutOn(12658) ? (!(startsWithFrom)) : (startsWithFrom)) ? here.next : here;
    if ((mutOn(12659) ? (!_without.contains(without.word) && !_weights.contains(without.next.word)) : ((mutOn(12660) ? (_without.contains(without.word)) : (!_without.contains(without.word))) || (mutOn(12661) ? (_weights.contains(without.next.word)) : (!_weights.contains(without.next.word)))))) return null;
    return (mutOn(12662) ? (!(startsWithFrom)) : (startsWithFrom)) ? (mutOn(12663) ? (4) : (3)) : (mutOn(12664) ? (3) : (2));
  }

  /// "أول واحدة 12", "والتانية 10", "وآخر واحدة 8".
  int? _ordinalAt(_Place here) {
    final bare = (mutOn(12665) ? (!(here.word.startsWith('و'))) : mutOn(12666) ? (here.word.endsWith('و')) : (here.word.startsWith('و'))) ? here.word.substring((mutOn(12667) ? (2) : (1))) : here.word;
    if ((mutOn(12668) ? (_oneSet.contains(bare) || _setOf.containsKey(here.next.word)) : (_oneSet.contains(bare) && _setOf.containsKey(here.next.word)))) {
      if (!mutOn(12669)) { _say(_setOf[here.next.word]!, here); }
      if (!mutOn(12670)) { _say('مجموعه', here.next); }
      return (mutOn(12671) ? (3) : (2));
    }
    final ordinal = (mutOn(12672) ? (!(_ordinals.contains(bare))) : (_ordinals.contains(bare))) ? bare : _theOrdinals[bare];
    if (ordinal == null) return null;
    final isOne = _one.contains(here.next.word);
    final isAlone = (mutOn(12674) ? (_theOrdinals.containsKey(bare) && here.next.isNumber || _startsHere(here)) : ((mutOn(12675) ? (_theOrdinals.containsKey(bare) || here.next.isNumber) : (_theOrdinals.containsKey(bare) && here.next.isNumber)) && _startsHere(here)));
    if ((mutOn(12676) ? (!isOne || !isAlone) : ((mutOn(12677) ? (isOne) : (!isOne)) && (mutOn(12678) ? (isAlone) : (!isAlone))))) return null;
    if (!mutOn(12679)) { _say(ordinal, here); }
    if (!mutOn(12680)) { _say('مجموعه', (mutOn(12681) ? (!(isOne)) : (isOne)) ? here.next : here); }
    return (mutOn(12682) ? (!(isOne)) : (isOne)) ? (mutOn(12683) ? (3) : (2)) : (mutOn(12684) ? (2) : (1));
  }

  /// Not "الرجل التانية 10".
  bool _startsHere(_Place here) => (mutOn(12685) ? (here.word.startsWith('و') || here.before.isMark && here.before.isNumber) : ((mutOn(12686) ? (here.word.startsWith('و') && here.before.isMark) : ((mutOn(12687) ? (here.word.endsWith('و')) : (here.word.startsWith('و'))) || here.before.isMark)) || here.before.isNumber));

  /// "3 في 10 دمبل 20 كيلو". Not "3 في 10 دمبل 3 في 12 …", the start of a name.
  int? _barAt(_Place here) {
    final isWeight =
        (mutOn(12688) ? (_bars.contains(here.word) && here.next.isNumber || !_countsSomething.contains(here.next.next.word)) : ((mutOn(12689) ? (_bars.contains(here.word) || here.next.isNumber) : (_bars.contains(here.word) && here.next.isNumber)) && (mutOn(12690) ? (_countsSomething.contains(here.next.next.word)) : (!_countsSomething.contains(here.next.next.word)))));
    if ((mutOn(12691) ? (!isWeight && !_followsNumbers(here)) : ((mutOn(12692) ? (isWeight) : (!isWeight)) || (mutOn(12693) ? (_followsNumbers(here)) : (!_followsNumbers(here)))))) return null;
    if (!mutOn(12694)) { _say('بوزن', here); }
    return (mutOn(12695) ? (2) : (1));
  }

  bool _followsNumbers(_Place here) =>
      (mutOn(12696) ? (here.before.isNumber && (_countsSomething.contains(here.before.word) && here.before.before.isNumber)) : (here.before.isNumber || ((mutOn(12697) ? (_countsSomething.contains(here.before.word) || here.before.before.isNumber) : (_countsSomething.contains(here.before.word) && here.before.before.isNumber)))));
}
