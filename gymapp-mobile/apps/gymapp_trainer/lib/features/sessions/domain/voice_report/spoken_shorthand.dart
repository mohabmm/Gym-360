import 'report_token.dart';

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
      i += _failureAt(i) ?? _withoutWeightAt(i) ?? _ordinalAt(i) ?? _barAt(i) ?? _asSaid(i);
    }
  }

  String _wordAt(int i) => i >= 0 && i < _said.length ? _said[i].word : '';
  bool _isNumber(int i) => i >= 0 && i < _said.length && _said[i].isNumber;

  int _asSaid(int i) {
    _out.add(_said[i]);
    return 1;
  }

  void _say(String word, int i) => _out.add(ReportToken(TokenKind.word, _said[i].start, _said[i].end, word: word));

  /// "لحد الفشل" adds nothing to the reps; in "3 في الفشل" they are not known.
  int? _failureAt(int i) {
    if (_toFailure.contains(_wordAt(i))) return 1;
    if (!_failure.contains(_wordAt(i + 1))) return null;
    if (_until.contains(_wordAt(i))) return 2;
    if (!_times.contains(_wordAt(i)) || !_isNumber(i - 1)) return null;
    _say('مجموعات', i + 1);
    return 2;
  }

  /// "سكوات من غير وزن 3 في 15" was done all the same.
  int? _withoutWeightAt(int i) {
    final at = _wordAt(i) == 'من' ? i + 1 : i;
    return _without.contains(_wordAt(at)) && _weights.contains(_wordAt(at + 1)) ? at + 2 - i : null;
  }

  /// "أول واحدة 12", "والتانية 10", "وآخر واحدة 8".
  int? _ordinalAt(int i) {
    final word = _wordAt(i);
    final bare = word.startsWith('و') ? word.substring(1) : word;
    final ordinal = _ordinals.contains(bare) ? bare : _theOrdinals[bare];
    if (ordinal == null) return null;
    final isOne = _one.contains(_wordAt(i + 1));
    final isAlone = _theOrdinals.containsKey(bare) && _isNumber(i + 1) && _startsHere(i);
    if (!isOne && !isAlone) return null;
    _say(ordinal, i);
    _say('مجموعه', isOne ? i + 1 : i);
    return isOne ? 2 : 1;
  }

  /// Not "الرجل التانية 10".
  bool _startsHere(int i) => _wordAt(i).startsWith('و') || (i > 0 && (_said[i - 1].isMark || _said[i - 1].isNumber));

  /// "3 في 10 دمبل 20 كيلو". Not "3 في 10 دمبل 3 في 12 …", the start of a name.
  int? _barAt(int i) {
    final isWeight = _bars.contains(_wordAt(i)) && _isNumber(i + 1) && !_countsSomething.contains(_wordAt(i + 2));
    if (!isWeight || !_followsNumbers(i)) return null;
    _say('بوزن', i);
    return 1;
  }

  bool _followsNumbers(int i) => _isNumber(i - 1) || (_countsSomething.contains(_wordAt(i - 1)) && _isNumber(i - 2));
}
