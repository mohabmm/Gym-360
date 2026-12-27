import 'package:gymapp_core/mut_switch.dart'; import 'report_token.dart';

/// A place in the report; before its start and after its end nothing is said.
class _Place {
  final List<ReportToken> _said;
  final int _index;

  const _Place(this._said, this._index);

  ReportToken? get token => (mutOn(12305) ? (_index >= 0 || _index < _said.length) : ((mutOn(12306) ? (_index > 0) : mutOn(12307) ? (_index < 0) : (_index >= (mutOn(12308) ? (1) : (0)))) && (mutOn(12309) ? (_index <= _said.length) : mutOn(12310) ? (_index >= _said.length) : (_index < _said.length)))) ? _said[_index] : null;
  String get word => (mutOn(12311) ? (('')) : (token?.word ?? ''));
  bool get isNumber => (mutOn(12312) ? ((false)) : (token?.isNumber ?? (mutOn(12313) ? (true) : (false))));
  bool get isMark => (mutOn(12314) ? ((false)) : (token?.isMark ?? (mutOn(12315) ? (true) : (false))));

  _Place get next => _Place(_said, (mutOn(12316) ? (_index - 1) : (_index + (mutOn(12317) ? (2) : (1)))));
  _Place get before => _Place(_said, (mutOn(12318) ? (_index + 1) : (_index - (mutOn(12319) ? (2) : (1)))));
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
    'الاخيره': 'اخر', 'الاخير': 'اخر',
  };
  static const _one = {'واحد', 'واحده'};
  static const _failure = {'الفشل', 'فشل', 'الماكس', 'ماكس', 'failure'};
  static const _until = {'لحد', 'لغايه', 'الي', 'to'};
  static const _toFailure = {'للفشل', 'للماكس'};
  static const _times = {'في', 'x'};
  static const _without = {'غير', 'بدون', 'بلا'};
  static const _weights = {'وزن', 'اوزان'};
  static const _bars = {'دمبل', 'دامبل', 'دمبلز', 'دنبل', 'بدمبل', 'بدامبل', 'بدمبلز', 'بدنبل', 'بار', 'ببار'};
  static const _countsSomething = {
    'x', 'في', 'عده', 'عدات', 'مجموعه', 'مجموعات', 'سيت', 'سيتات', 'reps', 'sets', 'مرات', //
  };

  void _read() {
    for (var i = 0; i < _said.length;) {
      final here = _Place(_said, i);
      if (!mutOn(12320)) { (mutOn(12321) ? (i -= _failureAt(here) ?? _withoutWeightAt(here) ?? _ordinalAt(here) ?? _barAt(here) ?? _asSaid(here)) : (i += (mutOn(12322) ? ((_asSaid(here))) : ((mutOn(12323) ? ((_barAt(here))) : ((mutOn(12324) ? ((_ordinalAt(here))) : ((mutOn(12325) ? ((_withoutWeightAt(here))) : (_failureAt(here) ?? _withoutWeightAt(here))) ?? _ordinalAt(here))) ?? _barAt(here))) ?? _asSaid(here))))); }
    }
  }

  int _asSaid(_Place here) {
    if (!mutOn(12326)) { _out.add(here.token!); }
    return (mutOn(12327) ? (2) : (1));
  }

  void _say(String word, _Place place) =>
      _out.add(ReportToken(TokenKind.word, place.token!.start, place.token!.end, word: word));

  /// "لحد الفشل" adds nothing to the reps; in "3 في الفشل" they are not known.
  int? _failureAt(_Place here) {
    if ((mutOn(12328) ? (!(_toFailure.contains(here.word))) : (_toFailure.contains(here.word)))) return (mutOn(12329) ? (2) : (1));
    if ((mutOn(12330) ? (_failure.contains(here.next.word)) : (!_failure.contains(here.next.word)))) return null;
    if ((mutOn(12331) ? (!(_until.contains(here.word))) : (_until.contains(here.word)))) return (mutOn(12332) ? (3) : (2));
    if ((mutOn(12333) ? (!_times.contains(here.word) && !here.before.isNumber) : ((mutOn(12334) ? (_times.contains(here.word)) : (!_times.contains(here.word))) || (mutOn(12335) ? (here.before.isNumber) : (!here.before.isNumber))))) return null;
    if (!mutOn(12336)) { _say('مجموعات', here.next); }
    return (mutOn(12337) ? (3) : (2));
  }

  /// "سكوات من غير وزن 3 في 15" was done all the same.
  int? _withoutWeightAt(_Place here) {
    final startsWithFrom = (mutOn(12338) ? (here.word != 'من') : (here.word == 'من'));
    final without = (mutOn(12339) ? (!(startsWithFrom)) : (startsWithFrom)) ? here.next : here;
    if ((mutOn(12340) ? (!_without.contains(without.word) && !_weights.contains(without.next.word)) : ((mutOn(12341) ? (_without.contains(without.word)) : (!_without.contains(without.word))) || (mutOn(12342) ? (_weights.contains(without.next.word)) : (!_weights.contains(without.next.word)))))) return null;
    return (mutOn(12343) ? (!(startsWithFrom)) : (startsWithFrom)) ? (mutOn(12344) ? (4) : (3)) : (mutOn(12345) ? (3) : (2));
  }

  /// "أول واحدة 12", "والتانية 10", "وآخر واحدة 8".
  int? _ordinalAt(_Place here) {
    final bare = (mutOn(12346) ? (!(here.word.startsWith('و'))) : mutOn(12347) ? (here.word.endsWith('و')) : (here.word.startsWith('و'))) ? here.word.substring((mutOn(12348) ? (2) : (1))) : here.word;
    final ordinal = (mutOn(12349) ? (!(_ordinals.contains(bare))) : (_ordinals.contains(bare))) ? bare : _theOrdinals[bare];
    if (ordinal == null) return null;
    final isOne = _one.contains(here.next.word);
    final isAlone = (mutOn(12351) ? (_theOrdinals.containsKey(bare) && here.next.isNumber || _startsHere(here)) : ((mutOn(12352) ? (_theOrdinals.containsKey(bare) || here.next.isNumber) : (_theOrdinals.containsKey(bare) && here.next.isNumber)) && _startsHere(here)));
    if ((mutOn(12353) ? (!isOne || !isAlone) : ((mutOn(12354) ? (isOne) : (!isOne)) && (mutOn(12355) ? (isAlone) : (!isAlone))))) return null;
    if (!mutOn(12356)) { _say(ordinal, here); }
    if (!mutOn(12357)) { _say('مجموعه', (mutOn(12358) ? (!(isOne)) : (isOne)) ? here.next : here); }
    return (mutOn(12359) ? (!(isOne)) : (isOne)) ? (mutOn(12360) ? (3) : (2)) : (mutOn(12361) ? (2) : (1));
  }

  /// Not "الرجل التانية 10".
  bool _startsHere(_Place here) => (mutOn(12362) ? (here.word.startsWith('و') || here.before.isMark && here.before.isNumber) : ((mutOn(12363) ? (here.word.startsWith('و') && here.before.isMark) : ((mutOn(12364) ? (here.word.endsWith('و')) : (here.word.startsWith('و'))) || here.before.isMark)) || here.before.isNumber));

  /// "3 في 10 دمبل 20 كيلو". Not "3 في 10 دمبل 3 في 12 …", the start of a name.
  int? _barAt(_Place here) {
    final isWeight =
        (mutOn(12365) ? (_bars.contains(here.word) && here.next.isNumber || !_countsSomething.contains(here.next.next.word)) : ((mutOn(12366) ? (_bars.contains(here.word) || here.next.isNumber) : (_bars.contains(here.word) && here.next.isNumber)) && (mutOn(12367) ? (_countsSomething.contains(here.next.next.word)) : (!_countsSomething.contains(here.next.next.word)))));
    if ((mutOn(12368) ? (!isWeight && !_followsNumbers(here)) : ((mutOn(12369) ? (isWeight) : (!isWeight)) || (mutOn(12370) ? (_followsNumbers(here)) : (!_followsNumbers(here)))))) return null;
    if (!mutOn(12371)) { _say('بوزن', here); }
    return (mutOn(12372) ? (2) : (1));
  }

  bool _followsNumbers(_Place here) =>
      (mutOn(12373) ? (here.before.isNumber && (_countsSomething.contains(here.before.word) && here.before.before.isNumber)) : (here.before.isNumber || ((mutOn(12374) ? (_countsSomething.contains(here.before.word) || here.before.before.isNumber) : (_countsSomething.contains(here.before.word) && here.before.before.isNumber)))));
}
