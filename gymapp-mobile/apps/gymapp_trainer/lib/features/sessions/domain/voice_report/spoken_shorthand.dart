import 'report_token.dart';

/// A place in the report; before its start and after its end nothing is said.
class _Place {
  final List<ReportToken> _said;
  final int _index;

  const _Place(this._said, this._index);

  ReportToken? get token => _index >= 0 && _index < _said.length ? _said[_index] : null;
  String get word => token?.word ?? '';
  bool get isNumber => token?.isNumber ?? false;
  bool get isMark => token?.isMark ?? false;

  _Place get next => _Place(_said, _index + 1);
  _Place get before => _Place(_said, _index - 1);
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
      i += _failureAt(here) ?? _withoutWeightAt(here) ?? _ordinalAt(here) ?? _barAt(here) ?? _asSaid(here);
    }
  }

  int _asSaid(_Place here) {
    _out.add(here.token!);
    return 1;
  }

  void _say(String word, _Place place) =>
      _out.add(ReportToken(TokenKind.word, place.token!.start, place.token!.end, word: word));

  /// "لحد الفشل" adds nothing to the reps; in "3 في الفشل" they are not known.
  int? _failureAt(_Place here) {
    if (_toFailure.contains(here.word)) return 1;
    if (!_failure.contains(here.next.word)) return null;
    if (_until.contains(here.word)) return 2;
    if (!_times.contains(here.word) || !here.before.isNumber) return null;
    _say('مجموعات', here.next);
    return 2;
  }

  /// "سكوات من غير وزن 3 في 15" was done all the same.
  int? _withoutWeightAt(_Place here) {
    final startsWithFrom = here.word == 'من';
    final without = startsWithFrom ? here.next : here;
    if (!_without.contains(without.word) || !_weights.contains(without.next.word)) return null;
    return startsWithFrom ? 3 : 2;
  }

  /// "أول واحدة 12", "والتانية 10", "وآخر واحدة 8".
  int? _ordinalAt(_Place here) {
    final bare = here.word.startsWith('و') ? here.word.substring(1) : here.word;
    final ordinal = _ordinals.contains(bare) ? bare : _theOrdinals[bare];
    if (ordinal == null) return null;
    final isOne = _one.contains(here.next.word);
    final isAlone = _theOrdinals.containsKey(bare) && here.next.isNumber && _startsHere(here);
    if (!isOne && !isAlone) return null;
    _say(ordinal, here);
    _say('مجموعه', isOne ? here.next : here);
    return isOne ? 2 : 1;
  }

  /// Not "الرجل التانية 10".
  bool _startsHere(_Place here) => here.word.startsWith('و') || here.before.isMark || here.before.isNumber;

  /// "3 في 10 دمبل 20 كيلو". Not "3 في 10 دمبل 3 في 12 …", the start of a name.
  int? _barAt(_Place here) {
    final isWeight =
        _bars.contains(here.word) && here.next.isNumber && !_countsSomething.contains(here.next.next.word);
    if (!isWeight || !_followsNumbers(here)) return null;
    _say('بوزن', here);
    return 1;
  }

  bool _followsNumbers(_Place here) =>
      here.before.isNumber || (_countsSomething.contains(here.before.word) && here.before.before.isNumber);
}
