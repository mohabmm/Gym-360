import 'package:gymapp_core/mut_switch.dart'; import 'report_time.dart';
import 'report_token.dart';
import 'set_load.dart';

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
  static const _repWords = {'عده', 'عدات', 'عدد', 'عداد', 'تكرار', 'تكرارات', 'ريب', 'ريبس', 'ريبز', 'reps', 'rep'};
  static const _kilos = {'كيلو', 'كجم', 'كيلوجرام', 'كيلوغرام', 'كيلوهات', 'ك', 'كج', 'kg'};
  static const _weightWords = {'ب', 'بوزن', 'وزن', 'علي', 'باوزان', 'اوزان', 'بحمل'};
  static const _noise = {
    'كل', 'واحده', 'واحد', 'منهم', 'من', 'يعني', 'حوالي', 'تقريبا', 'الاولي', 'اولي', 'التانيه', 'تانيه', //
    'التالته', 'تالته', 'الرابعه', 'رابعه', 'الخامسه', 'خامسه', 'الاخيره', 'اخيره', 'فيهم', 'فيها', 'او', 'ل', 'of', 'each',
  };
  static const _ordinals = {'اول', 'تاني', 'تالت', 'رابع', 'خامس', 'سادس', 'اولي', 'الاولي'};
  static const _last = {'اخر'};
  static const _did = {'عملها', 'عملنا', 'عمل', 'كانت', 'كان', 'جاب', 'طلع', 'خلصها', 'لعبها'};
  static const _beforeLastReps = {..._did, ..._noise, ..._times};
  static const _each = {'رجل', 'ايد', 'ناحيه', 'جنب', 'دراع', 'ذراع', 'يد'};
  static const _rest = {'راحه', 'ريست', 'rest'};
  static const _gauges = {'سرعه', 'انحدار', 'مستوي', 'ليفل', 'level', 'speed', 'ميل'};
  static const _exerciseWords = {'تمرين', 'تمارين'};

  ReportToken? _at(Spot i) => (mutOn(11128) ? (i <= tokens.length) : mutOn(11129) ? (i >= tokens.length) : (i < tokens.length)) ? tokens[i] : null;
  bool _number(Spot i) => (mutOn(11130) ? ((false)) : (_at(i)?.isNumber ?? (mutOn(11131) ? (true) : (false))));
  bool _is(Spot i, Set<String> words) => matches(_at(i), words);

  /// [token] is one of [words], also with "و", "ف" or "ب" stuck to it.
  static bool matches(ReportToken? token, Set<String> words) {
    final word = token != null && token.isWord ? token.word : '';
    return (mutOn(11134) ? (words.contains(word) && words.contains(_withoutParticle(word))) : (words.contains(word) || words.contains(_withoutParticle(word))));
  }

  static String _withoutParticle(String word) {
    if (word.length < 2) return word;
    final first = word[0];
    final isParticle = first == 'و' || first == 'ف' || (first == 'ب' && word.length > 4);
    return isParticle ? word.substring(1) : word;
  }

  SpokenTime? _time(Spot i) => _clock.read(i);

  /// The load starting at token [i], or null when the words there are not about numbers.
  /// [SetLoad.end] is the index of the token after it.
  SetLoad? read(Spot i) => _aside(i) ?? _lastSet(i) ?? _taggedWeight(i) ?? _timed(i) ?? _counted(i);

  SetLoad? _aside(Spot i) {
    if (_perSide(i)) return SetLoad(isOdd: true, end: i + 2);
    if (_number(i) && _is(i + 1, _exerciseWords)) return SetLoad(isOdd: true, end: i + 2);
    final rest = _is(i, _rest);
    if (!rest && !_is(i, _gauges)) return null;
    final j = _skipNoise(i + 1);
    final time = rest ? _time(j) : null;
    if (time != null) return SetLoad(isOdd: true, end: time.end);
    return _number(j) ? SetLoad(isOdd: true, end: j + 1) : null;
  }

  bool _perSide(Spot i) => (_at(i)?.word == 'كل' || _at(i)?.word == 'لكل') && _is(i + 1, _each);

  SetLoad? _lastSet(Spot i) {
    if (!_is(i, _last) || !_is(i + 1, _setWords)) return null;
    var j = i + 2;
    while (_is(j, _beforeLastReps)) {
      j++;
    }
    if (!_isReps(j)) return null;
    return SetLoad(lastReps: tokens[j].value, end: _afterRepWord(j + 1));
  }

  /// "ب 60", "بستين", "على 60", "وزن 60".
  SetLoad? _taggedWeight(Spot i) {
    final at = _number(i) && tokens[i].particle == 'ب' ? i : i + 1;
    if (at > i && !_is(i, _weightWords)) return null;
    return _number(at) && _time(at) == null ? _weight(at, tied: true) : null;
  }

  SetLoad? _timed(Spot i) {
    final time = _time(i);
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
    final value = tokens[i].value;
    if (_is(i + 1, _kilos)) return _weight(i, tied: false);
    if (_is(i + 1, _setWords)) return _afterSets(i + 2, value);
    if (_is(i + 1, _repWords)) return _afterReps(i + 2, value);
    return _is(i + 1, _times) ? _setsTimesReps(i) : _justNumbers(i);
  }

  /// "12", "12 عدة", "12 و 10 و 8", "8-12".
  SetLoad _justNumbers(Spot i) {
    final list = _list(i, stop: _kilos);
    final isOne = list.values.length == 1;
    return SetLoad(
      reps: list.values,
      sets: isOne ? null : list.values.length.toDouble(),
      isLone: isOne && !_is(list.end, _repWords) && !list.isRange,
      isRange: list.isRange,
      check: list.isRange,
      end: _afterRepWord(list.end),
    );
  }

  /// "3 مجموعات" … "في 10" / "كل مجموعة 10" / "12 10 8" / "30 ثانية".
  SetLoad _afterSets(Spot i, double sets) {
    var j = _skipNoise(i);
    if (_is(j, _times)) j = _skipNoise(j + 1);
    if (_is(j, _setWords)) j = _skipNoise(j + 1);
    j = _pastComma(j);
    final time = _time(j);
    if (time != null) return SetLoad(sets: sets, seconds: time.seconds, end: time.end);
    if (!_isReps(j)) return SetLoad(sets: sets, end: i);
    final list = _list(j, stop: _kilos);
    return SetLoad(
        sets: sets, reps: list.values, isRange: list.isRange, check: list.isRange, end: _afterRepWord(list.end));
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
    if (_is(j + 1, _setWords)) return SetLoad(reps: [first], sets: tokens[j].value, end: j + 2);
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
    return SetLoad(
        sets: first, reps: [second], weights: [tokens[j + 2].value], end: _is(j + 3, _kilos) ? j + 4 : j + 3);
  }

  SetLoad _timesReps(double first, Spot j) {
    final list = _list(j, stop: _kilos, acrossCommas: (mutOn(11321) ? (true) : (false)));
    final second = tokens[j].value;
    final end = _afterRepWord(list.end);
    // "12 في 3" is 3 sets of 12: nobody does 12 sets of 3.
    final swapped = (mutOn(11322) ? ((first > 10 && second <= 10) && (first >= 6 && second <= 5 && list.values.length == 1)) : (((mutOn(11323) ? (first > 10 || second <= 10) : ((mutOn(11324) ? (first >= 10) : mutOn(11325) ? (first <= 10) : (first > (mutOn(11326) ? (11) : (10)))) && (mutOn(11327) ? (second < 10) : mutOn(11328) ? (second > 10) : (second <= (mutOn(11329) ? (11) : (10))))))) || ((mutOn(11330) ? (first >= 6 && second <= 5 || list.values.length == 1) : ((mutOn(11331) ? (first >= 6 || second <= 5) : ((mutOn(11332) ? (first > 6) : mutOn(11333) ? (first < 6) : (first >= (mutOn(11334) ? (7) : (6)))) && (mutOn(11335) ? (second < 5) : mutOn(11336) ? (second > 5) : (second <= (mutOn(11337) ? (6) : (5)))))) && (mutOn(11338) ? (list.values.length != 1) : (list.values.length == (mutOn(11339) ? (2) : (1)))))))));
    return (mutOn(11340) ? (!(swapped)) : (swapped))
        ? SetLoad(sets: second, reps: [first], check: (mutOn(11341) ? (false) : (true)), end: end)
        : SetLoad(sets: first, reps: list.values, isRange: list.isRange, check: list.isRange, end: end);
  }

  SetLoad _weight(Spot i, {required bool tied}) {
    final (:values, :end) = _kiloList(i);
    final time = _is(end, _times) ? _time(end + 1) : null;
    // "جري 5 كيلو في 30 دقيقة": a distance, not a weight.
    if (time != null) return SetLoad(seconds: time.seconds, check: true, end: time.end);
    final repsAt = _is(end, _times) ? end + 1 : end;
    if (values.length > 1 || !_isReps(repsAt)) return SetLoad(weights: values, tied: tied, end: end);
    return SetLoad(weights: values, reps: [tokens[repsAt].value], tied: tied, end: _afterRepWord(repsAt + 1));
  }

  /// "60 و 65 و 70 كيلو" or "60 كيلو 65 كيلو".
  ({List<double> values, Spot end}) _kiloList(Spot i) {
    if (!_is(i + 1, _kilos)) {
      final list = _list(i);
      return (values: list.values, end: _is(list.end, _kilos) ? list.end + 1 : list.end);
    }
    final values = [tokens[i].value];
    var end = i + 2;
    for (var j = _skipNoise(end); _number(j) && _is(j + 1, _kilos); j = _skipNoise(end)) {
      values.add(tokens[j].value);
      end = j + 2;
    }
    return (values: values, end: end);
  }

  ({double sets, Spot end})? _count(Spot i, {required bool needsSetWord}) {
    if (_is(i, _twoSets)) return (sets: 2, end: i + 1);
    if (!_number(i)) return null;
    if (_is(i + 1, _setWords)) return (sets: tokens[i].value, end: i + 2);
    return needsSetWord || !_plain(i) ? null : (sets: tokens[i].value, end: i + 1);
  }

  /// "12 و 10 و 8", "12، 10، 8" or "8-12".
  ({List<double> values, Spot end, bool isRange}) _list(Spot i, {Set<String> stop = const {}, bool acrossCommas = true}) {
    final values = [tokens[i].value];
    var end = i + 1;
    while (true) {
      final k = _listNext(end, acrossCommas: acrossCommas);
      if (_at(k)?.kind == TokenKind.dash && _number(k + 1)) return (values: values, end: k + 2, isRange: true);
      if (!_continuesList(k, stop)) break;
      values.add(tokens[k].value);
      end = k + 1;
    }
    return (values: values, end: end, isRange: false);
  }

  bool _continuesList(Spot i, Set<String> stop) => _plain(i) && !_is(i + 1, stop) && tokens[i].particle != 'ب';

  Spot _listNext(Spot i, {required bool acrossCommas}) {
    var k = _skipNoise(i);
    if (acrossCommas && _at(k)?.kind == TokenKind.comma) k = _skipNoise(k + 1);
    return _at(k)?.word == 'و' ? k + 1 : k;
  }

  /// A number that stands for itself: not "3 في", "3 مجموعات" or "3 دقايق".
  bool _plain(Spot i) => _number(i) && !_is(i + 1, _times) && !_is(i + 1, _setWords) && _time(i) == null;

  /// A plain number that is not a weight.
  bool _isReps(Spot i) => _plain(i) && !_is(i + 1, _kilos) && tokens[i].particle != 'ب';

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
