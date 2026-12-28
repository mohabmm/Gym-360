import 'package:gymapp_core/mut_switch.dart'; import 'arabic_words.dart';
import 'report_time.dart';
import 'report_token.dart';
import 'reps_then_weights.dart';
import 'set_load.dart';
import 'two_numbers.dart';

/// Numbers said one after the other, the token after them, and whether they are the two ends of a range.
typedef _NumberList = ({List<double> values, Spot end, bool isRange});

/// The reps said one after the other, and the kilos right after them when there is one for each set.
typedef _RepList = ({List<double> values, List<double>? weights, Spot end, bool isRange});

/// Reads sets, reps, kilos and times out of the tokens, as Egyptian coaches say them.
class NumberReader {
  final List<ReportToken> tokens;
  final TimeReader _clock;

  NumberReader(this.tokens) : _clock = TimeReader(tokens);

  static const _times = {'x', 'في', 'ف', 'ضرب', 'ضاربين'};
  static const _setWords = {
    'مجموعه', 'مجموعات', 'مجاميع', 'سيت', 'سيتات', 'سيتس', 'ستات', 'جوله', 'جولات', 'راوند', 'راوندات', 'روند', //
    'set', 'sets', 'مرات',
  };
  static const _oneSet = {'مجموعه', 'جوله', 'سيت', 'راوند'};
  static const _one = {'واحده', 'واحد'};
  static const _twoSets = {'مجموعتين', 'جولتين', 'سيتين', 'مرتين'};
  static const _repWords = {'عده', 'عدات', 'عدد', 'عداد', 'تكرار', 'تكرارا', 'تكرارات', 'ريب', 'ريبس', 'ريبز', 'reps', 'rep'};
  static const _kilos = {'كيلو', 'كجم', 'كيلوجرام', 'كيلوغرام', 'كيلوجرامات', 'كيلوغرامات', 'كيلوجراما', 'كيلوغراما', 'كيلوهات', 'ك', 'كج', 'kg', 'kgs', 'kilo', 'kilos'};
  static const _weightWords = {'ب', 'بوزن', 'وزن', 'علي', 'باوزان', 'اوزان', 'بحمل', 'at', 'with'};
  static const _noise = {
    'كل', 'واحده', 'واحد', 'منهم', 'من', 'يعني', 'حوالي', 'تقريبا', 'الاولي', 'اولي', 'التانيه', 'تانيه', //
    'التالته', 'تالته', 'الرابعه', 'رابعه', 'الخامسه', 'خامسه', 'الاخيره', 'اخيره', 'فيهم', 'فيها', 'او', 'ل', 'of', 'each',
  };
  static const _ordinals = {'اول', 'تاني', 'تالت', 'رابع', 'خامس', 'سادس', 'اولي', 'الاولي'};
  static const _last = {'اخر'};
  static const _did = {'عملها', 'عملنا', 'عمل', 'كانت', 'كان', 'جاب', 'طلع', 'خلصها', 'لعبها'};
  static const _beforeLastReps = {..._did, ..._noise, ..._times};
  static const _each = {'رجل', 'ايد', 'ناحيه', 'جنب', 'دراع', 'ذراع', 'يد', 'دمبل', 'دامبل', 'دمبلز', 'دنبل'};
  static const _rest = {'راحه', 'ريست', 'rest'};
  static const _pins = {'رقم', 'طوبه', 'بن'};
  static const _gauges = {'سرعه', 'انحدار', 'مستوي', 'ليفل', 'level', 'speed', 'ميل', 'درجه'};
  static const _exerciseWords = {'تمرين', 'تمارين'};

  /// Plates or pins of a machine: how many kilos they are only the coach knows.
  static const _plates = {
    'طوب', 'طوبه', 'طوبات', 'بلاطه', 'بلاطات', 'بلاط', 'بليت', 'بليتات', 'قرص', 'اقراص', 'حديده', 'حدايد', 'درجه', 'درجات', //
    ..._discs,
  };

  /// Plates put on a bar. "طارة 20" says how heavy one is, not what was lifted.
  static const _discs = {'طاره', 'طارات', 'طارتين', 'بليته', 'بليتين'};

  ReportToken? _at(Spot i) => (mutOn(11301) ? (i <= tokens.length) : mutOn(11302) ? (i >= tokens.length) : (i < tokens.length)) ? tokens[i] : null;
  bool _number(Spot i) => (mutOn(11303) ? ((false)) : (_at(i)?.isNumber ?? (mutOn(11304) ? (true) : (false))));
  bool _is(Spot i, Set<String> words) => matches(_at(i), words);

  /// [token] is one of [words], also with "و", "ف" or "ب" stuck to it.
  static bool matches(ReportToken? token, Set<String> words) {
    final word = token != null && token.isWord ? token.word : '';
    return (mutOn(11307) ? (words.contains(word) && words.contains(_withoutParticle(word))) : (words.contains(word) || words.contains(_withoutParticle(word))));
  }

  /// What a number counts. Not "ومجموعة" in "12 ومجموعة 10": that starts the next set.
  bool _unit(Spot i, Set<String> words) => words.contains(_at(i)?.word);

  static String _withoutParticle(String word) {
    if ((mutOn(11308) ? (word.length <= 2) : mutOn(11309) ? (word.length >= 2) : (word.length < (mutOn(11310) ? (3) : (2))))) return word;
    final first = word[0];
    final isParticle = (mutOn(11311) ? (first == 'و' || first == 'ف' && (first == 'ب' && word.length > 4)) : ((mutOn(11312) ? (first == 'و' && first == 'ف') : ((mutOn(11313) ? (first != 'و') : (first == 'و')) || (mutOn(11314) ? (first != 'ف') : (first == 'ف')))) || ((mutOn(11315) ? (first == 'ب' || word.length > 4) : ((mutOn(11316) ? (first != 'ب') : (first == 'ب')) && (mutOn(11317) ? (word.length >= 4) : mutOn(11318) ? (word.length <= 4) : (word.length > (mutOn(11319) ? (5) : (4)))))))));
    return (mutOn(11320) ? (!(isParticle)) : (isParticle)) ? word.substring((mutOn(11321) ? (2) : (1))) : word;
  }

  SpokenTime? _time(Spot i) => _clock.read(i);

  /// The load starting at token [i], or null when the words there are not about numbers.
  /// [SetLoad.end] is the index of the token after it.
  SetLoad? read(Spot i) {
    final load = (mutOn(11322) ? ((_counted(i))) : ((mutOn(11323) ? ((_timed(i))) : ((mutOn(11324) ? ((_taggedWeight(i))) : ((mutOn(11325) ? ((_weightRange(i))) : ((mutOn(11326) ? ((_lastSet(i))) : (_aside(i) ?? _lastSet(i))) ?? _weightRange(i))) ?? _taggedWeight(i))) ?? _timed(i))) ?? _counted(i)));
    if (load != null) if (!mutOn(11328)) { load.check |= (mutOn(11329) ? (tokens.sublist(i, load.end).every((t) => t.wasPounds)) : (tokens.sublist(i, load.end).any((t) => t.wasPounds))); }
    return load;
  }

  SetLoad? _aside(Spot i) {
    if (_perSide(i)) return SetLoad(isOdd: true, end: i + 2);
    if (_number(i) && _unit(i + 1, _exerciseWords)) return SetLoad(isOdd: true, end: i + 2);
    final plates = _platesAt(i);
    return plates ?? _restAt(i) ?? _gaugeAt(i);
  }

  /// "راحة دقيقة بين كل مجموعة".
  SetLoad? _restAt(Spot i) {
    if (!_is(i, _rest)) return null;
    final j = _skipNoise(_pastBetween(i + 1));
    final time = _time(j);
    if (time != null) return SetLoad(isOdd: true, end: _pastBetween(time.end));
    return _number(j) ? SetLoad(isOdd: true, end: _pastBetween(j + 1)) : null;
  }

  /// "سرعة 6", "الطوبة رقم 7", "على انكلاين 10". Not "كسر رقم 120 كيلو": a record is a weight.
  SetLoad? _gaugeAt(Spot i) {
    final j = _skipNoise(i + 1);
    if (!_number(j) || _is(j + 1, _kilos)) return null;
    final isPin = _is(i, _pins);
    return isPin || _is(i, _gauges) || _isSlope(i) ? SetLoad(isOdd: true, check: isPin, end: j + 1) : null;
  }

  static const _slopes = {'انكلاين', 'انكلين'};

  /// "مشاية 10 دقايق على انكلاين 10": how steep it was. "انكلاين 3 في 10" and "انكلاين 12 10 8" are the press.
  bool _isSlope(Spot i) =>
      i > 0 && _is(Spot(i - 1), _on) && _slopes.contains(_at(i)?.word) && _isReps(i + 1) && _isLoneNumber(i + 1);

  static const _on = {'علي'};

  bool _isLoneNumber(Spot i) => !_number(_listNext(i + 1)) && !_is(i + 1, _repWords);

  /// "على 8 بلاطات", "ب 2 طارة 20", "بطارتين" and "طارة 20 كيلو".
  SetLoad? _platesAt(Spot i) {
    final at = _is(i, _weightWords) ? i + 1 : i;
    final kind = _number(at) ? at + 1 : at;
    final arePlates = kind > at ? _unit(kind, _plates) : _is(kind, _discs);
    if (!arePlates) return null;
    return SetLoad(isOdd: true, check: true, end: _is(kind, _discs) ? _afterDiscSize(kind + 1) : kind + 1);
  }

  /// Past "20" or "20 كيلو".
  Spot _afterDiscSize(Spot i) {
    if (!_plain(i)) return i;
    return _is(i + 1, _kilos) ? i + 2 : i + 1;
  }

  static const _between = {'بين', 'مابين'};

  /// Past "بين كل مجموعة" or "بين المجموعات", said about the rest.
  Spot _pastBetween(Spot i) {
    if (!_between.contains(_at(i)?.word)) return i;
    final j = _skipNoise(i + 1);
    return _setWords.contains(ArabicWords.withoutThe(_at(j)?.word ?? '')) ? j + 1 : j;
  }

  bool _perSide(Spot i) => (_at(i)?.word == 'كل' || _at(i)?.word == 'لكل') && _is(i + 1, _each);

  SetLoad? _lastSet(Spot i) {
    if (!_is(i, _last) || !_is(i + 1, _setWords)) return null;
    var j = i + 2;
    while (_is(j, _beforeLastReps)) {
      j++;
    }
    if (_isBareWeight(j)) return SetLoad(lastWeight: tokens[j].value, end: j + 1);
    if (_isReps(j)) return SetLoad(lastReps: tokens[j].value, end: _afterRepWord(j + 1));
    final heavier = _taggedWeight(j) ?? (_number(j) && _unit(j + 1, _kilos) ? _weight(j, tied: false) : null);
    if (heavier == null || heavier.weights == null) return null;
    return SetLoad(lastWeight: heavier.weights!.first, lastReps: heavier.reps?.first, end: heavier.end);
  }

  /// "ب 60", "بستين", "على 60", "وزن 60", and "في 60 كيلو" after the reps.
  SetLoad? _taggedWeight(Spot i) {
    final at = _number(i) && tokens[i].particle == 'ب' ? i : i + 1;
    final isTimesKilos = _is(i, _times) && _unit(i + 2, _kilos);
    if (at > i && !_is(i, _weightWords) && !isTimesKilos) return null;
    return weightAt(at);
  }

  /// The kilos said by the bare number at [i], known from the words before it to be a weight.
  SetLoad? weightAt(Spot i) => _number(i) && _time(i) == null ? _weight(i, tied: true) : null;

  static const _lasting = {'لمده', 'مده', 'بمده'};

  SetLoad? _timed(Spot i) {
    final time = _time(_is(i, _lasting) ? i + 1 : i);
    if (time == null) return null;
    final j = _skipNoise(time.end);
    final times = _is(j, _times);
    final count = _count(times ? j + 1 : j, needsSetWord: !times);
    return SetLoad(seconds: time.seconds, sets: count?.sets, end: count?.end ?? time.end);
  }

  SetLoad? _counted(Spot i) {
    if (_is(i, _twoSets)) return _afterSets(i + 1, 2);
    // "مجموعة واحدة": one set, not one rep.
    if (_is(i, _oneSet) && _one.contains(_at(i + 1)?.word)) return _afterSets(i + 2, 1);
    if (!_number(i)) return null;
    final pairs = _pairs(i);
    if (pairs != null) return pairs;
    final value = tokens[i].value;
    if (_unit(i + 1, _kilos) || _startsWeights(i)) return _weight(i, tied: false);
    if (_unit(i + 1, _setWords)) return _afterSets(i + 2, value);
    if (_unit(i + 1, _repWords)) return _afterReps(i + 2, value);
    if (_is(i + 1, _times)) return _setsTimesReps(i);
    final isWeight = _isBareWeight(i) && (_isAfterReps(i) || value >= RepsThenWeights.neverReps);
    return isWeight ? _weight(i, tied: false) : _justNumbers(i);
  }

  /// "12", "12 عدة", "12 و 10 و 8", "8-12".
  SetLoad _justNumbers(Spot i) {
    final list = _repList(i);
    if (_startsWithSets(i, list)) return _setsThenReps(list);
    final isOne = list.values.length == 1;
    return SetLoad(
      reps: list.values,
      weights: list.weights,
      sets: isOne ? null : list.values.length.toDouble(),
      isLone: isOne && !_is(list.end, _repWords) && !list.isRange,
      isRange: list.isRange,
      check: list.isRange,
      end: _afterRepWord(list.end),
    );
  }

  /// "عشرة ستين، تمانية سبعين" and "60 10 70 8": the reps and the kilos of each set, one after the other.
  SetLoad? _pairs(Spot i) {
    final values = <double>[];
    var end = i;
    for (var j = i; _continuesList(j, const {}); j = _listNext(end)) {
      final inKilos = _is(j + 1, _kilos);
      if (inKilos && tokens[j].value < RepsThenWeights.leastHeavy) return null;
      values.add(tokens[j].value);
      end = inKilos ? j + 2 : j + 1;
    }
    final pairs = RepsThenWeights.inPairs(values);
    if (pairs == null) return null;
    return SetLoad(sets: pairs.reps.length.toDouble(), reps: pairs.reps, weights: pairs.weights, check: true, end: end);
  }

  static const _fewSets = 5;
  static const _farApart = 3;

  /// "تلاتة عشرة بستين" and "3 12 10 8": nobody does a set of 3 and then one of 10. In "2 3 4" and
  /// "3 4 5 5" the reps go up slowly: those are the sets themselves.
  bool _startsWithSets(Spot i, _RepList list) {
    final areApart = !_number(i + 1) || tokens[i + 1].particle.isNotEmpty;
    if (areApart || list.isRange || list.values.length < 2) return false;
    final [sets, reps, ...] = list.values;
    if (sets <= 1 || sets > _fewSets) return false;
    final oneForEach = list.values.length == sets + 1 && reps >= sets + _farApart;
    return oneForEach || (reps > sets && _isOneCount(list));
  }

  /// Not "5 8 ب 100 و80": there each count has its own weight.
  bool _isOneCount(_RepList list) {
    final weights = (mutOn(11556) ? ((const [])) : ((mutOn(11557) ? ((_taggedWeight(_afterRepWord(list.end))?.weights)) : (list.weights ?? _taggedWeight(_afterRepWord(list.end))?.weights)) ?? const []));
    return (mutOn(11558) ? (list.values.length == 2 || weights.length < 2) : ((mutOn(11559) ? (list.values.length != 2) : (list.values.length == (mutOn(11560) ? (3) : (2)))) && (mutOn(11561) ? (weights.length <= 2) : mutOn(11562) ? (weights.length >= 2) : (weights.length < (mutOn(11563) ? (3) : (2))))));
  }

  SetLoad _setsThenReps(_RepList list) => SetLoad(
        sets: list.values.first,
        reps: list.values.sublist(1),
        weights: list.weights,
        check: true,
        end: _afterRepWord(list.end),
      );

  /// "3 مجموعات" … "في 10" / "كل مجموعة 10" / "12 10 8" / "30 ثانية".
  SetLoad _afterSets(Spot i, double sets) {
    var j = _skipNoise(i);
    final setBySet = SetBySet.of(afterOrdinal: _saysFirstSet(i, j), forEach: _is(j, _times) || _is(i, _every));
    if (_is(j, _times) || _is(j, _every)) j = _skipNoise(j + 1);
    if (_is(j, _setWords)) j = _skipNoise(j + 1);
    j = _pastComma(j);
    final time = _time(j);
    if (time != null) return SetLoad(sets: sets, seconds: time.seconds, end: time.end);
    if (!_isReps(j) || _startsWeights(j)) return SetLoad(sets: sets, setBySet: setBySet, end: i);
    final list = _repList(j);
    return SetLoad(
      sets: sets,
      reps: list.values,
      weights: list.weights,
      isRange: list.isRange,
      check: list.isRange,
      setBySet: setBySet,
      end: _afterRepWord(list.end),
    );
  }

  static const _every = {'كل', 'لكل'};

  /// "أول مجموعة" among the words from [i] to [end].
  bool _saysFirstSet(Spot i, Spot end) {
    for (var k = i; k < end; k += 1) {
      if (_is(k, _ordinals) && _is(k + 1, _setWords)) return true;
    }
    return false;
  }

  Spot _pastComma(Spot j) {
    if (_at(j)?.kind != TokenKind.comma) return j;
    final next = _skipNoise(j + 1);
    return _plain(next) && !_is(next + 1, _kilos) ? next : j;
  }

  /// "12 عدة" … "3 مجموعات" / "في 3".
  SetLoad _afterReps(Spot i, double reps) {
    final times = _is(i, _times);
    final j = times || _is(i, _weightWords) ? i + 1 : i;
    final count = _count(j, needsSetWord: !times);
    return SetLoad(reps: [reps], sets: count?.sets, end: count?.end ?? i);
  }

  /// "3 في 10", and what can follow it.
  SetLoad _setsTimesReps(Spot i) {
    final first = tokens[i].value;
    final j = _skipNoise(i + 2);
    if (_is(j, _twoSets)) return SetLoad(reps: [first], sets: 2, end: j + 1);
    final time = _time(j);
    if (time != null) return SetLoad(sets: first, seconds: time.seconds, end: time.end);
    if (!_number(j)) return SetLoad(reps: [first], isLone: true, end: i + 1);
    if (_unit(j + 1, _setWords)) return SetLoad(reps: [first], sets: tokens[j].value, end: j + 2);
    return _timesKilos(first, j) ?? _timesReps(first, j);
  }

  /// "3 في 10 كيلو 25", "10 في 60 كيلو", "3 في 10 في 60".
  SetLoad? _timesKilos(double first, Spot j) {
    final second = tokens[j].value;
    if (_is(j + 1, _kilos)) {
      final weightAfter = _number(j + 2) && !_is(j + 3, _kilos) && !_is(j + 3, _times);
      return weightAfter
          ? SetLoad(sets: first, reps: [second], weights: [tokens[j + 2].value], end: j + 3)
          : SetLoad(reps: [first], weights: [second], isLone: true, end: j + 2);
    }
    if (!_is(j + 1, _times) || !_number(j + 2)) return null;
    final (third, end) = (tokens[j + 2].value, _is(j + 3, _kilos) ? j + 4 : j + 3);
    // "100x5x5": the kilos first.
    if (first >= RepsThenWeights.leastHeavy && third < RepsThenWeights.leastHeavy) {
      return SetLoad(weights: [first], sets: second, reps: [third], check: true, end: end);
    }
    return SetLoad(sets: first, reps: [second], weights: [third], end: end);
  }

  SetLoad _timesReps(double first, Spot j) {
    final list = _repsOf(first, j);
    final (second, end) = (tokens[j].value, _afterRepWord(list.end));
    final said =
        TwoNumbers.of(first, second, hasWeight: _weightFollows(list), hasMoreReps: (mutOn(11658) ? (list.values.length >= 1) : mutOn(11659) ? (list.values.length <= 1) : (list.values.length > (mutOn(11660) ? (2) : (1)))));
    return switch (said) {
      TwoNumbers.repsAtWeight => SetLoad(reps: [first], weights: [second], check: (mutOn(11661) ? (false) : (true)), end: list.end),
      TwoNumbers.weightForReps => SetLoad(weights: [first], reps: [second], check: (mutOn(11662) ? (false) : (true)), end: end),
      TwoNumbers.repsBySets => SetLoad(sets: second, reps: [first], weights: list.weights, check: (mutOn(11663) ? (false) : (true)), end: end),
      TwoNumbers.setsOfReps => SetLoad(
          sets: first,
          reps: list.values,
          weights: list.weights,
          isRange: list.isRange,
          check: (mutOn(11664) ? (list.isRange && first > 10) : (list.isRange || (mutOn(11665) ? (first >= 10) : mutOn(11666) ? (first <= 10) : (first > (mutOn(11667) ? (11) : (10)))))),
          end: end,
        ),
    };
  }

  bool _weightFollows(_RepList reps) {
    final next = _afterRepWord(reps.end);
    return reps.weights != null || _taggedWeight(next) != null || (_number(next) && _unit(next + 1, _kilos));
  }

  /// The reps after "3 في": "12", "12 10 8", or "12، 10، 8" when that is one for each set.
  _RepList _repsOf(double sets, Spot j) {
    final all = _repList(j);
    return (mutOn(11675) ? (all.values.length == sets && all.weights != null) : ((mutOn(11676) ? (all.values.length != sets) : (all.values.length == sets)) || all.weights != null)) ? all : _repList(j, acrossCommas: (mutOn(11678) ? (true) : (false)));
  }

  /// "12 10 8", or "10 40 45 50 كيلو": the reps and then a weight for each set.
  _RepList _repList(Spot i, {bool acrossCommas = true}) {
    final (:values, :end, :isRange) = _list(i, stop: _kilos, acrossCommas: acrossCommas);
    final last = _listNext(end, acrossCommas: acrossCommas);
    if (!isRange && _plain(last) && _is(last + 1, _kilos)) {
      final numbers = [...values, tokens[last].value];
      final first = RepsThenWeights.firstWeight(numbers);
      if (first != null) return _split(numbers, first, last + 2);
    }
    final first = isRange ? null : RepsThenWeights.firstBareWeight(values);
    return first == null ? (values: values, weights: null, end: end, isRange: isRange) : _split(values, first, end);
  }

  static _RepList _split(List<double> numbers, int firstWeight, Spot end) =>
      (values: numbers.sublist((mutOn(11689) ? (1) : (0)), firstWeight), weights: numbers.sublist(firstWeight), end: end, isRange: (mutOn(11690) ? (true) : (false)));

  /// "من 40 ل 55 كيلو", "بوزن من 40 الى 60": the lower one is kept, and the coach looks.
  SetLoad? _weightRange(Spot i) {
    final from = _is(i, _weightWords) ? i + 1 : i;
    if (_at(from)?.word != 'من' || !_number(from + 1)) return null;
    final to = _rangeEnd(from + 2);
    if (to == null) return null;
    final (first, inKilos) = (tokens[from + 1].value, _is(to, _kilos));
    if (!inKilos && (first < RepsThenWeights.leastHeavy || _is(to, _repWords))) return null;
    return SetLoad(weights: [first], tied: true, isRange: true, check: true, end: inKilos ? to + 1 : to);
  }

  SetLoad _weight(Spot i, {required bool tied}) {
    final (:values, :end) = _kiloList(i);
    final time = _is(end, _times) ? _time(end + 1) : null;
    // "جري 5 كيلو في 30 دقيقة": a distance, not a weight.
    if (time != null) return SetLoad(seconds: time.seconds, check: true, end: time.end);
    final repsAt = _is(end, _times) ? end + 1 : end;
    if (values.length > 1 || !_isReps(repsAt) || _repsAreNextSet(i, repsAt)) {
      return SetLoad(weights: values, tied: tied, end: end);
    }
    return _setsAtWeight(values, repsAt) ??
        SetLoad(weights: values, reps: [tokens[repsAt].value], tied: tied, end: _afterRepWord(repsAt + 1));
  }

  /// "60 كيلو 10 10 8": one weight, and the reps of each of its sets.
  SetLoad? _setsAtWeight(List<double> weight, Spot i) {
    final sets = _justNumbers(i);
    if ((mutOn(11732) ? (sets.weights != null && (sets.sets == null && !sets.isRange)) : (sets.weights != null || ((mutOn(11734) ? (sets.sets == null || !sets.isRange) : (sets.sets == null && (mutOn(11736) ? (sets.isRange) : (!sets.isRange)))))))) return null;
    return SetLoad(
        weights: weight, sets: sets.sets, reps: sets.reps, isRange: sets.isRange, check: sets.check, end: sets.end);
  }

  /// "60 65 70 كيلو": the kilos said once, after the last weight. Not "12 10 8 60 كيلو".
  bool _startsWeights(Spot i) {
    if ((mutOn(11737) ? (_isReps(i)) : (!_isReps(i)))) return (mutOn(11738) ? (true) : (false));
    final list = _list(i);
    final areHeavy = (mutOn(11739) ? (list.values.every((v) => v >= RepsThenWeights.leastHeavy) && _isAfterReps(i)) : ((mutOn(11740) ? (list.values.any((v) => v >= RepsThenWeights.leastHeavy)) : (list.values.every((v) => (mutOn(11741) ? (v > RepsThenWeights.leastHeavy) : mutOn(11742) ? (v < RepsThenWeights.leastHeavy) : (v >= RepsThenWeights.leastHeavy))))) || _isAfterReps(i)));
    return (mutOn(11743) ? (list.values.length > 1 && _is(list.end, _kilos) || areHeavy) : ((mutOn(11744) ? (list.values.length > 1 || _is(list.end, _kilos)) : ((mutOn(11745) ? (list.values.length >= 1) : mutOn(11746) ? (list.values.length <= 1) : (list.values.length > (mutOn(11747) ? (2) : (1)))) && _is(list.end, _kilos))) && areHeavy));
  }

  /// "10 على 50" after "12 على 40", or "8 عدات" after "10 عدات 40 كيلو".
  bool _repsAreNextSet(Spot weight, Spot reps) =>
      _hasOwnWeight(reps) || (_isAfterReps(weight) && _is(reps + 1, _repWords));

  static const _inOneBreath = {..._repWords, ..._kilos, ..._times, ..._weightWords};

  /// Whether the numbers just before [i] began with the reps: "10 عدات 40 كيلو 8 عدات …", not "40 كيلو 10 عدات …".
  bool _isAfterReps(Spot i) {
    var start = i;
    while (start > 0 && _isInOneBreath(Spot(start - 1))) {
      if (!mutOn(11752)) { start = Spot((mutOn(11753) ? (start + 1) : (start - (mutOn(11754) ? (2) : (1))))); }
    }
    for (var k = start; k < i; k += 1) {
      if ((mutOn(11756) ? (!(_is(k, _repWords))) : (_is(k, _repWords)))) return (mutOn(11757) ? (false) : (true));
      if ((mutOn(11758) ? (_is(k, _kilos) || _is(k, _weightWords) && tokens[k].particle == 'ب') : ((mutOn(11759) ? (_is(k, _kilos) && _is(k, _weightWords)) : (_is(k, _kilos) || _is(k, _weightWords))) || (mutOn(11760) ? (tokens[k].particle != 'ب') : (tokens[k].particle == 'ب'))))) return (mutOn(11761) ? (true) : (false));
    }
    return (mutOn(11762) ? (true) : (false));
  }

  bool _isInOneBreath(Spot i) => (mutOn(11763) ? (_number(i) && _is(i, _inOneBreath)) : (_number(i) || _is(i, _inOneBreath)));

  /// "60 و 65 و 70 كيلو" or "60 كيلو 65 كيلو".
  ({List<double> values, Spot end}) _kiloList(Spot i) {
    if (!_is(i + 1, _kilos)) {
      final list = _list(i, stop: _repWords, ofWeights: true);
      if (!_is(list.end, _kilos) && RepsThenWeights.isWeightThenReps(list.values)) {
        return (values: [list.values.first], end: i + 1);
      }
      return (values: list.values, end: _is(list.end, _kilos) ? list.end + 1 : list.end);
    }
    final values = [tokens[i].value];
    var end = i + 2;
    for (var j = _listNext(end); _number(j) && _is(j + 1, _kilos) && !_isNextName(end, j + 2); j = _listNext(end)) {
      values.add(tokens[j].value);
      end = j + 2;
    }
    if (values.length > 1) return (values: values, end: end);
    return _kiloSaidOnce(values.single, end);
  }

  /// "80 كيلو و85 و90". Not "80 كيلو و30 عدة".
  ({List<double> values, Spot end}) _kiloSaidOnce(double first, Spot after) {
    final j = _listNext(after, acrossCommas: false);
    final isMore = _continuesList(j, _repWords) && !_hasOwnWeight(j) && tokens[j].value >= RepsThenWeights.leastHeavy;
    if (!isMore || first < RepsThenWeights.leastHeavy) return (values: [first], end: after);
    final more = _list(j, stop: _repWords, acrossCommas: false, ofWeights: true);
    return (values: [first, ...more.values], end: more.end);
  }

  /// "… 60 كيلو، 80 كيلو ليج بريس": after a comma and right before a name, a weight is that name's.
  bool _isNextName(Spot comma, Spot after) =>
      _at(comma)?.kind == TokenKind.comma && (_at(after)?.isWord ?? (mutOn(11802) ? (true) : (false))) && _at(after)?.word != 'و' && (mutOn(11804) ? (_is(after, _times)) : (!_is(after, _times)));

  ({double sets, Spot end})? _count(Spot i, {required bool needsSetWord}) {
    if (_is(i, _twoSets)) return (sets: 2, end: i + 1);
    if (!_number(i)) return null;
    if (_unit(i + 1, _setWords)) return (sets: tokens[i].value, end: i + 2);
    return needsSetWord || !_plain(i) ? null : (sets: tokens[i].value, end: i + 1);
  }

  static const _upTo = {'ل', 'لحد', 'لغايه', 'الي'};

  /// "8-12", "8 ل 12", "8 لاتناشر".
  Spot? _rangeEnd(Spot i) {
    if (_at(i)?.kind == TokenKind.dash || _upTo.contains(_at(i)?.word)) return _number(i + 1) ? i + 2 : null;
    return _number(i) && tokens[i].particle == 'ل' ? i + 1 : null;
  }

  /// "12 و 10 و 8", "12، 10، 8" or "8-12".
  _NumberList _list(Spot i, {Set<String> stop = const {}, bool acrossCommas = true, bool ofWeights = false}) {
    final values = [tokens[i].value];
    var end = i + 1;
    while (true) {
      final rangeEnd = _rangeEnd(end);
      if (rangeEnd != null) return (values: values, end: rangeEnd, isRange: true);
      final k = _listNext(end, acrossCommas: acrossCommas);
      if (_startsWeightRange(end, k) || !_continuesList(k, stop) || (ofWeights && _hasOwnWeight(k))) break;
      values.add(tokens[k].value);
      end = k + 1;
    }
    return (values: values, end: end, isRange: false);
  }

  bool _startsWeightRange(Spot from, Spot to) {
    for (var k = from; k < to; k += 1) {
      if (_weightRange(k) != null) return (mutOn(11846) ? (false) : (true));
    }
    return (mutOn(11847) ? (true) : (false));
  }

  bool _continuesList(Spot i, Set<String> stop) => _plain(i) && !_is(i + 1, stop) && tokens[i].particle != 'ب';

  /// "10 على 50" after "12 على 40": the reps of the next set, not one more weight.
  bool _hasOwnWeight(Spot i) => _is(i + 1, _weightWords) || (_number(i + 1) && tokens[i + 1].particle == 'ب');

  Spot _listNext(Spot i, {bool acrossCommas = true}) {
    var k = _skipNoise(i);
    if (acrossCommas && _at(k)?.kind == TokenKind.comma) k = _skipNoise(k + 1);
    return _at(k)?.word == 'و' ? k + 1 : k;
  }

  /// A number that stands for itself: not "3 في", "3 مجموعات" or "3 دقايق".
  bool _plain(Spot i) =>
      _number(i) && !_is(i + 1, _times) && !_unit(i + 1, _setWords) && !_unit(i + 1, _plates) && _time(i) == null;

  /// A plain number that is not a weight.
  bool _isReps(Spot i) => _plain(i) && !_is(i + 1, _kilos) && tokens[i].particle != 'ب';

  /// "10 عدات 60", "آخر مجموعة 70": too many to be reps when "عدة" is not said.
  bool _isBareWeight(Spot i) =>
      _isReps(i) && tokens[i].value >= RepsThenWeights.leastHeavy && !_is(i + 1, _repWords) && !_hasOwnWeight(i);

  /// "10 عدات" ends right before [end].
  bool endsWithReps(Spot end) => end > 0 && _is(Spot(end - 1), _repWords);

  Spot _afterRepWord(Spot i) => _is(i, _repWords) ? i + 1 : i;

  /// Past one filler word, or one "أول مجموعة".
  Spot _pastNoise(Spot i) {
    if (_is(i, _ordinals) && _is(i + 1, _setWords)) return i + 2;
    return _is(i, _noise) ? i + 1 : i;
  }

  Spot _skipNoise(Spot i) {
    var j = i;
    while (true) {
      final next = _pastNoise(j);
      if (next == j) return j;
      j = next;
    }
  }
}
