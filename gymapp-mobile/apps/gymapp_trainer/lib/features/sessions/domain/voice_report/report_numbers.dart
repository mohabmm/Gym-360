import 'report_token.dart';

/// What the coach said about sets, reps, weight or time in one breath: "3 في 10 ب 60 كيلو".
class SetLoad {
  double? sets;
  List<double>? reps;
  List<double>? weights;
  double? seconds;

  /// "آخر مجموعة 8".
  double? lastReps;

  /// "8-12": the lower bound is kept.
  bool isRange;

  /// One bare number with no "sets" or "reps" word.
  bool isLone;

  /// Read in a way worth a second look (swapped, a range, speed or rest times left out).
  bool check;

  /// A weight said with "ب" or "على": it follows its exercise.
  final bool tied;

  /// Said after "و": starts something new.
  bool afterAnd;

  /// Nothing about sets: rest time, speed, "per leg".
  final bool isOdd;

  int start;
  int end;

  /// How strongly the text separates this from what came before (comma, full stop, "وبعدين").
  double gap = 0;

  SetLoad({
    this.sets,
    this.reps,
    this.weights,
    this.seconds,
    this.lastReps,
    this.isRange = false,
    this.isLone = false,
    this.check = false,
    this.tied = false,
    this.afterAnd = false,
    this.isOdd = false,
    this.start = 0,
    this.end = 0,
  });

  bool get isOnlyWeight => weights != null && reps == null && sets == null && seconds == null;
  bool get isOnlySets => sets != null && reps == null && seconds == null;
  bool get isOnlyTime => seconds != null && sets == null;

  /// Gives an "only sets" load its reps or time.
  bool get completesSets =>
      (reps != null && (sets == null || sets == reps!.length)) || (seconds != null && sets == null);

  /// Adds [next] when it says more about the same sets; false when it starts new ones.
  bool absorb(SetLoad next, {required bool afterStop, required bool afterComma}) {
    if (next.isOdd || next.lastReps != null) {
      lastReps = next.lastReps ?? lastReps;
      return check = true;
    }
    if (next.isOnlyWeight) return _absorbWeight(next, separated: afterComma || afterStop);
    if (afterStop || next.afterAnd || isOnlyWeight || _clashes(next)) return false;
    sets = next.sets ?? sets;
    reps = next.reps ?? reps;
    weights = next.weights ?? weights;
    seconds = next.seconds ?? seconds;
    isLone = isLone && next.sets == null;
    isRange = isRange || next.isRange;
    check = check || next.check;
    return true;
  }

  bool _absorbWeight(SetLoad next, {required bool separated}) {
    if (separated) return false;
    if (weights != null) return check = true;
    weights = next.weights;
    return true;
  }

  bool _clashes(SetLoad next) =>
      (sets != null && next.sets != null) ||
      (weights != null && next.weights != null) ||
      ((reps ?? seconds) != null && (next.reps ?? next.seconds) != null) ||
      (isLone && next.sets == null);
}

/// Reads sets, reps, kilos and times out of the tokens, as Egyptian coaches say them.
class NumberReader {
  final List<ReportToken> tokens;

  const NumberReader(this.tokens);

  static const _times = {'x', 'في', 'ف', 'ضرب', 'ضاربين'};
  static const _setWords = {
    'مجموعه', 'مجموعات', 'مجاميع', 'سيت', 'سيتات', 'سيتس', 'ستات', 'جوله', 'جولات', 'راوند', 'راوندات', 'روند', //
    'set', 'sets', 'مرات',
  };
  static const _twoSets = {'مجموعتين', 'جولتين', 'سيتين', 'مرتين'};
  static const _repWords = {'عده', 'عدات', 'عدد', 'عداد', 'تكرار', 'تكرارات', 'ريب', 'ريبس', 'ريبز', 'reps', 'rep'};
  static const _kilos = {'كيلو', 'كجم', 'كيلوجرام', 'كيلوغرام', 'كيلوهات', 'ك', 'كج', 'kg'};
  static const _seconds = {'ثانيه', 'ثواني', 'ثوان', 'sec', 'seconds'};
  static const _minutes = {'دقيقه', 'دقايق', 'min', 'minutes'};
  static const _hours = {'ساعه'};
  static const _twoOf = {'دقيقتين': 120.0, 'ثانيتين': 2.0, 'ساعتين': 7200.0};
  static const _parts = {'نص': 0.5, 'ربع': 0.25};
  static const _weightWords = {'ب', 'بوزن', 'وزن', 'علي', 'باوزان', 'اوزان', 'بحمل'};
  static const _noise = {
    'كل', 'واحده', 'واحد', 'منهم', 'من', 'يعني', 'حوالي', 'تقريبا', 'الاولي', 'اولي', 'التانيه', 'تانيه', //
    'التالته', 'تالته', 'الرابعه', 'رابعه', 'الخامسه', 'خامسه', 'الاخيره', 'اخيره', 'فيهم', 'فيها', 'او', 'ل', 'of', 'each',
  };
  static const _ordinals = {'اول', 'تاني', 'تالت', 'رابع', 'خامس', 'سادس', 'اولي', 'الاولي'};
  static const _last = {'اخر'};
  static const _did = {'عملها', 'عملنا', 'عمل', 'كانت', 'كان', 'جاب', 'طلع', 'خلصها', 'لعبها'};
  static const _each = {'رجل', 'ايد', 'ناحيه', 'جنب', 'دراع', 'ذراع', 'يد'};
  static const _rest = {'راحه', 'ريست', 'rest'};
  static const _gauges = {'سرعه', 'انحدار', 'مستوي', 'ليفل', 'level', 'speed', 'ميل'};
  static const _exerciseWords = {'تمرين', 'تمارين'};
  static final _timePrefix = RegExp(r'^[وب](?=نص$|ربع$|دقيق|ساع|ثاني)');

  ReportToken? _at(int i) => i < tokens.length ? tokens[i] : null;
  bool _number(int i) => _at(i)?.isNumber ?? false;
  bool _is(int i, Set<String> words) => matches(_at(i), words);

  /// [token] is one of [words], also with "و", "ف" or "ب" stuck to it.
  static bool matches(ReportToken? token, Set<String> words) {
    if (token == null || !token.isWord) return false;
    final w = token.word;
    if (words.contains(w)) return true;
    if (w.length < 2 || !words.contains(w.substring(1))) return false;
    return w[0] == 'و' || w[0] == 'ف' || (w[0] == 'ب' && w.length > 4);
  }

  /// The load starting at token [i], or null when the words there are not about numbers.
  /// [SetLoad.end] is the index of the token after it.
  SetLoad? read(int i) => _aside(i) ?? _lastSet(i) ?? _taggedWeight(i) ?? _timed(i) ?? _counted(i);

  SetLoad? _aside(int i) {
    if (_perSide(i)) return SetLoad(isOdd: true, end: i + 2);
    if (_number(i) && _is(i + 1, _exerciseWords)) return SetLoad(isOdd: true, end: i + 2);
    final rest = _is(i, _rest);
    if (!rest && !_is(i, _gauges)) return null;
    final j = _skipNoise(i + 1);
    final time = rest ? _time(j) : null;
    if (time != null) return SetLoad(isOdd: true, end: time.end);
    return _number(j) ? SetLoad(isOdd: true, end: j + 1) : null;
  }

  bool _perSide(int i) => (_at(i)?.word == 'كل' || _at(i)?.word == 'لكل') && _is(i + 1, _each);

  SetLoad? _lastSet(int i) {
    if (!_is(i, _last) || !_is(i + 1, _setWords)) return null;
    var j = i + 2;
    while (_is(j, _did) || _is(j, _noise) || _is(j, _times)) {
      j++;
    }
    if (!_plain(j) || _is(j + 1, _kilos)) return null;
    return SetLoad(lastReps: tokens[j].value, end: _afterRepWord(j + 1));
  }

  /// "ب 60", "بستين", "على 60", "وزن 60".
  SetLoad? _taggedWeight(int i) {
    final at = _number(i) && tokens[i].particle == 'ب' ? i : i + 1;
    if (at > i && !_is(i, _weightWords)) return null;
    return _number(at) && _time(at) == null ? _weight(at, tied: true) : null;
  }

  SetLoad? _timed(int i) {
    final time = _time(i);
    if (time == null) return null;
    final j = _skipNoise(time.end);
    final times = _is(j, _times);
    final count = _count(times ? j + 1 : j, needsSetWord: !times);
    return SetLoad(seconds: time.seconds, sets: count?.sets, end: count?.end ?? time.end);
  }

  SetLoad? _counted(int i) {
    if (_is(i, _twoSets)) return _afterSets(i + 1, 2);
    if (!_number(i)) return null;
    final value = tokens[i].value;
    if (_is(i + 1, _kilos)) return _weight(i, tied: false);
    if (_is(i + 1, _setWords)) return _afterSets(i + 2, value);
    if (_is(i + 1, _repWords)) return _afterReps(i + 2, value);
    if (_is(i + 1, _times)) return _setsTimesReps(i);
    final list = _list(i, stop: _kilos);
    final named = _is(list.end, _repWords);
    return SetLoad(
      reps: list.values,
      sets: list.values.length > 1 ? list.values.length.toDouble() : null,
      isLone: list.values.length == 1 && !named && !list.isRange,
      isRange: list.isRange,
      check: list.isRange,
      end: _afterRepWord(list.end),
    );
  }

  /// "3 مجموعات" … "في 10" / "كل مجموعة 10" / "12 10 8" / "30 ثانية".
  SetLoad _afterSets(int i, double sets) {
    var j = _skipNoise(i);
    if (_is(j, _times)) j = _skipNoise(j + 1);
    if (_is(j, _setWords)) j = _skipNoise(j + 1);
    j = _pastComma(j);
    final time = _time(j);
    if (time != null) return SetLoad(sets: sets, seconds: time.seconds, end: time.end);
    if (!_plain(j) || _is(j + 1, _kilos) || tokens[j].particle == 'ب') return SetLoad(sets: sets, end: i);
    final list = _list(j, stop: _kilos);
    return SetLoad(
        sets: sets, reps: list.values, isRange: list.isRange, check: list.isRange, end: _afterRepWord(list.end));
  }

  int _pastComma(int j) {
    if (_at(j)?.kind != TokenKind.comma) return j;
    final next = _skipNoise(j + 1);
    return _plain(next) && !_is(next + 1, _kilos) ? next : j;
  }

  /// "12 عدة" … "3 مجموعات" / "في 3".
  SetLoad _afterReps(int i, double reps) {
    final times = _is(i, _times);
    final j = times || _is(i, _weightWords) ? i + 1 : i;
    final count = _count(j, needsSetWord: !times);
    return SetLoad(reps: [reps], sets: count?.sets, end: count?.end ?? i);
  }

  /// "3 في 10", and what can follow it.
  SetLoad _setsTimesReps(int i) {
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
  SetLoad? _timesKilos(double first, int j) {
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

  SetLoad _timesReps(double first, int j) {
    final list = _list(j, stop: _kilos, acrossCommas: false);
    final second = tokens[j].value;
    final end = _afterRepWord(list.end);
    // "12 في 3" is 3 sets of 12: nobody does 12 sets of 3.
    final swapped = (first > 10 && second <= 10) || (first >= 6 && second <= 5 && list.values.length == 1);
    return swapped
        ? SetLoad(sets: second, reps: [first], check: true, end: end)
        : SetLoad(sets: first, reps: list.values, isRange: list.isRange, check: list.isRange, end: end);
  }

  SetLoad _weight(int i, {required bool tied}) {
    final (:values, :end) = _kiloList(i);
    final time = _is(end, _times) ? _time(end + 1) : null;
    // "جري 5 كيلو في 30 دقيقة": a distance, not a weight.
    if (time != null) return SetLoad(seconds: time.seconds, check: true, end: time.end);
    final repsAt = _is(end, _times) ? end + 1 : end;
    final hasReps = values.length == 1 && _plain(repsAt) && !_is(repsAt + 1, _kilos) && tokens[repsAt].particle != 'ب';
    if (!hasReps) return SetLoad(weights: values, tied: tied, end: end);
    return SetLoad(weights: values, reps: [tokens[repsAt].value], tied: tied, end: _afterRepWord(repsAt + 1));
  }

  /// "60 و 65 و 70 كيلو" or "60 كيلو 65 كيلو".
  ({List<double> values, int end}) _kiloList(int i) {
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

  ({double sets, int end})? _count(int i, {required bool needsSetWord}) {
    if (_is(i, _twoSets)) return (sets: 2, end: i + 1);
    if (!_number(i)) return null;
    if (_is(i + 1, _setWords)) return (sets: tokens[i].value, end: i + 2);
    return needsSetWord || !_plain(i) ? null : (sets: tokens[i].value, end: i + 1);
  }

  /// "12 و 10 و 8", "12، 10، 8" or "8-12".
  ({List<double> values, int end, bool isRange}) _list(int i, {Set<String> stop = const {}, bool acrossCommas = true}) {
    final values = [tokens[i].value];
    var end = i + 1;
    while (true) {
      final k = _listNext(end, acrossCommas: acrossCommas);
      if (_at(k)?.kind == TokenKind.dash && _number(k + 1)) return (values: values, end: k + 2, isRange: true);
      if (!_plain(k) || _is(k + 1, stop) || tokens[k].particle == 'ب') break;
      values.add(tokens[k].value);
      end = k + 1;
    }
    return (values: values, end: end, isRange: false);
  }

  int _listNext(int i, {required bool acrossCommas}) {
    var k = _skipNoise(i);
    if (acrossCommas && _at(k)?.kind == TokenKind.comma) k = _skipNoise(k + 1);
    return _at(k)?.word == 'و' ? k + 1 : k;
  }

  /// A number that stands for itself: not "3 في", "3 مجموعات" or "3 دقايق".
  bool _plain(int i) => _number(i) && !_is(i + 1, _times) && !_is(i + 1, _setWords) && _time(i) == null;

  int _afterRepWord(int i) => _is(i, _repWords) ? i + 1 : i;

  int _skipNoise(int i) {
    var j = i;
    while (true) {
      if (_is(j, _ordinals) && _is(j + 1, _setWords)) {
        j += 2;
      } else if (_is(j, _noise)) {
        j++;
      } else {
        return j;
      }
    }
  }

  /// "30 ثانية", "دقيقة ونص", "نص ساعة", "دقيقتين".
  ({double seconds, int end})? _time(int i) {
    final token = _at(i);
    if (token == null) return null;
    if (token.isNumber) {
      final unit = _unit(_at(i + 1)?.word);
      return unit == 0 ? null : _withHalf(token.value * unit, unit, i + 2);
    }
    if (!token.isWord) return null;
    final word = token.word.replaceFirst(_timePrefix, '');
    final two = _twoOf[word];
    if (two != null) return (seconds: two, end: i + 1);
    final part = _parts[word];
    final next = _unit(_at(i + 1)?.word);
    if (part != null) return next < 60 ? null : (seconds: next * part, end: i + 2);
    final unit = _unit(word);
    return unit < 60 ? null : _withHalf(unit, unit, i + 1);
  }

  ({double seconds, int end}) _withHalf(double seconds, double unit, int i) =>
      _at(i)?.word == 'ونص' ? (seconds: seconds + unit / 2, end: i + 1) : (seconds: seconds, end: i);

  static double _unit(String? word) {
    if (word == null) return 0;
    if (_seconds.contains(word)) return 1;
    if (_minutes.contains(word)) return 60;
    return _hours.contains(word) ? 3600 : 0;
  }
}
