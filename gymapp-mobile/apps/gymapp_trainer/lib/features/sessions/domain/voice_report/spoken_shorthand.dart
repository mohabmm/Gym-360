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
      i += _countedAt(here) ?? _repsWithAt(here) ?? _labelAt(here) ?? _failureAt(here) ?? _withoutWeightAt(here) ?? _ordinalAt(here) ?? _barAt(here) ?? _asSaid(here);
    }
  }

  int _asSaid(_Place here) {
    _out.add(here.token!);
    return 1;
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
    final afterSets = here.before.isNumber || _countsSomething.contains(here.before.word);
    if (reps == null || !afterSets) return null;
    _say('x', here);
    _out.add(ReportToken(TokenKind.number, here.token!.start, here.token!.end, value: reps));
    return 1;
  }

  static const _reps = {'عده', 'عدات', 'تكرار', 'تكرارات', 'reps'};

  /// "3 مجموعات ب 10 عدات", "بعشر عدات": with ten reps, not ten kilos. Not "ب 40 عدات 12".
  int? _repsWithAt(_Place here) {
    final isApart = here.word == 'ب';
    final number = isApart ? here.next : here;
    final isWith = isApart || here.token?.particle == 'ب';
    if (!isWith || !number.isNumber || !_reps.contains(number.next.word) || _namesReps(number.next)) return null;
    final said = number.token!;
    _out.add(ReportToken(TokenKind.number, said.start, said.end, value: said.value, spelled: said.spelled));
    return isApart ? 2 : 1;
  }

  /// "عدات 12" and not "10 عدات 3 مجموعات": the word goes with the number after it.
  static bool _namesReps(_Place word) => word.next.isNumber && !_countsSomething.contains(word.next.next.word);

  static const _weightLabels = {'الاوزان', 'والاوزان'};
  static const _repsLabels = {'العدات', 'والعدات'};
  static const _weightWords = {'ب', 'وب', 'وزن', 'ووزن', 'بوزن', 'وبوزن', 'اوزان', 'باوزان', 'علي', 'وعلي'};

  /// "الاوزان 40 50 60 والعدات 12 10 8": a full stop keeps the two lists apart. "وزن 40 عدات 12" is "وزن 40 في 12".
  int? _labelAt(_Place here) {
    if (!here.next.isNumber) return null;
    if (_weightLabels.contains(here.word)) {
      _say('اوزان', here);
      return 1;
    }
    if (_isAfterWeight(here)) {
      _say('في', here);
      return 1;
    }
    if (!_repsLabels.contains(here.word)) return null;
    _out.add(ReportToken(TokenKind.stop, here.token!.start, here.token!.end));
    return 1;
  }

  static bool _isAfterWeight(_Place here) {
    final weight = here.before;
    if (!weight.isNumber || !_reps.contains(here.word) || !_namesReps(here)) return false;
    return weight.token!.particle == 'ب' || _weightWords.contains(weight.before.word);
  }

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
    if (_oneSet.contains(bare) && _setOf.containsKey(here.next.word)) {
      _say(_setOf[here.next.word]!, here);
      _say('مجموعه', here.next);
      return 2;
    }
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
