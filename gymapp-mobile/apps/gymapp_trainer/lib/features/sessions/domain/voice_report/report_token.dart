import 'arabic_words.dart';
import 'number_words.dart';
import 'typed_notes.dart';

enum TokenKind {
  word,
  number,

  /// A comma: the coach may still be on the same exercise.
  comma,

  /// A full stop, question mark or new line.
  stop,

  /// "8-12".
  dash,
}

/// A token's place in the report.
extension type const Spot(int index) implements int {
  Spot operator +(int steps) => Spot(index + steps);
}

/// One word, number or punctuation mark of the report, with where it stands in the original text.
class ReportToken {
  final TokenKind kind;
  final String word;
  final int start;
  int end;

  /// The number, whether written "12" or "اتناشر".
  double value;

  /// The particle stuck to a number word: "و" in "وعشرة", "ب" in "بستين".
  final String particle;
  final bool spelled;

  /// Said in pounds and turned into kilos.
  bool wasPounds = false;

  ReportToken(this.kind, this.start, this.end,
      {this.word = '', this.value = 0, this.particle = '', this.spelled = false});

  bool get isWord => kind == TokenKind.word;
  bool get isNumber => kind == TokenKind.number;

  /// A comma or a full stop.
  bool get isMark => kind == TokenKind.comma || kind == TokenKind.stop;
}

/// Cuts a report into tokens and joins numbers said in several words ("خمسة وعشرين" → 25).
abstract final class ReportTokenizer {
  static final _pattern = RegExp(
    // "12,5" is twelve and a half; "12,10,5" is three numbers.
    r'(\d+(?:[.٫]\d+|(?<!\d[,،]\d+)[,،](?:5|25|75)(?![\d,،]))?)|([×*xX](?=\s*\d)|@)|'
    "([\u0600-\u060B\u0620-\u065F\u066E-\u06FFa-zA-Z']+)"
    r'|([.!?؟;؛\n,،:])|(-|–)',
  );

  static const _kilo = {'كيلو', 'كجم', 'ك'};

  /// What is said after the whole kilos: "7 ونص".
  static const _andPart = {'ونص': 0.5, 'ونصف': 0.5, 'وربع': 0.25};

  /// "3 في 10 ونص ساعة مشاية": the half is the hour's.
  static const _timeUnits = {'ساعه', 'دقيقه'};

  static List<ReportToken> read(String text) {
    final out = <ReportToken>[];
    final said = _joined(_pattern.allMatches(TypedNotes.spellOut(ArabicWords.westernDigits(text))).map(_token).toList());
    for (final (i, token) in said.indexed) {
      final isPartOfTime = i + 1 < said.length && _timeUnits.contains(said[i + 1].word);
      isPartOfTime && _andPart.containsKey(token.word) ? out.add(token) : _append(out, token);
    }
    _poundsToKilos(out);
    return out;
  }

  static const _grams = {'جرام', 'غرام', 'جراما', 'غراما', 'جرامات', 'غرامات'};

  /// One word written as two: "خمسة و عشرين" is "خمسة وعشرين", "خمسة عشر" is 15, "كيلو جرام" is "كيلوجرام".
  static List<ReportToken> _joined(List<ReportToken> tokens) {
    final out = <ReportToken>[];
    for (final (i, token) in tokens.indexed) {
      final last = out.lastOrNull;
      final asOne = last == null ? null : _withAnd(last, token) ?? _teen(last, token, i + 1 < tokens.length ? tokens[i + 1].word : '');
      if (asOne != null) {
        out.last = asOne;
      } else if (last?.word == 'كيلو' && _grams.contains(token.word)) {
        last!.end = token.end;
      } else {
        out.add(token);
      }
    }
    return out;
  }

  static ReportToken? _withAnd(ReportToken and, ReportToken number) =>
      and.word != 'و' || !number.spelled || number.particle.isNotEmpty
          ? null
          : ReportToken(TokenKind.number, and.start, number.end,
              word: 'و${number.word}', value: number.value, particle: 'و', spelled: true);

  static const _manyReps = {'عدات', 'تكرارات', 'ريبس'};

  /// "خمسة عشر", "بخمس عشرة", "اثنا عشر". Not "تلاتة عشر عدات", three sets of ten.
  static ReportToken? _teen(ReportToken unit, ReportToken ten, String next) {
    if (_manyReps.contains(next)) return null;
    for (final particle in const ['', 'و', 'ب', 'ل']) {
      final value = unit.word.startsWith(particle) ? NumberWords.teen(unit.word.substring(particle.length), ten.word) : null;
      if (value == null) continue;
      return ReportToken(TokenKind.number, unit.start, ten.end,
          word: unit.word, value: value.toDouble(), particle: particle, spelled: true);
    }
    return null;
  }

  static const _pounds = {'باوند', 'باون', 'رطل', 'lb', 'lbs', 'pound', 'pounds'};

  /// The app keeps kilos: "45 باوند" is 20.5, to the nearest half.
  static void _poundsToKilos(List<ReportToken> tokens) {
    for (var i = 1; i < tokens.length; i++) {
      final number = tokens[i - 1];
      if (!number.isNumber || !_pounds.contains(tokens[i].word)) continue;
      number
        ..value = (number.value * 0.45359237 * 2).round() / 2
        ..wasPounds = true;
      tokens[i] = ReportToken(TokenKind.word, tokens[i].start, tokens[i].end, word: 'كيلو');
    }
  }

  static ReportToken _token(RegExpMatch m) {
    final (start, end) = (m.start, m.end);
    if (m[1] != null) {
      return ReportToken(TokenKind.number, start, end, value: double.parse(m[1]!.replaceAll(RegExp('[٫,،]'), '.')));
    }
    if (m[2] != null) return ReportToken(TokenKind.word, start, end, word: m[2] == '@' ? 'ب' : 'x');
    if (m[3] != null) return _word(ArabicWords.normalize(m[3]!), start, end);
    if (m[5] != null) return ReportToken(TokenKind.dash, start, end);
    return ReportToken(const {',', '،', ':'}.contains(m[4]) ? TokenKind.comma : TokenKind.stop, start, end);
  }

  static ReportToken _word(String word, int start, int end) {
    for (final particle in const ['', 'و', 'ب', 'ل']) {
      final value = word.startsWith(particle) ? NumberWords.valueOf(word.substring(particle.length)) : null;
      if (value == null) continue;
      return ReportToken(TokenKind.number, start, end,
          word: word, value: value.toDouble(), particle: particle, spelled: true);
    }
    return ReportToken(TokenKind.word, start, end, word: word);
  }

  static const _one = {'واحد', 'واحده'};
  static const _notCounted = {'ايد', 'دراع', 'ذراع', 'رجل', 'كل', 'بذراع', 'بدراع', 'بايد', 'برجل'};

  static void _append(List<ReportToken> out, ReportToken next) {
    // "دراع واحدة", "كل واحدة": not a number.
    if (_one.contains(next.word) && out.isNotEmpty && _notCounted.contains(out.last.word)) {
      out.add(ReportToken(TokenKind.word, next.start, next.end, word: next.word));
      return;
    }
    final number = _partOf(out, next) ?? _sumWith(out, next);
    if (number == null) {
      out.add(next);
      return;
    }
    number.value += next.isNumber ? next.value : _andPart[next.word]!;
    out.last.end = next.end;
    if (next.isNumber) _joinHundred(out);
  }

  /// "مية خمسة وعشرين": 125, said without "و" after the hundred.
  static void _joinHundred(List<ReportToken> out) {
    if (out.length < 2 || out.last.value >= 100 || out.last.particle.isNotEmpty) return;
    final hundred = out[out.length - 2];
    if (!hundred.spelled || !_isHundreds(hundred.value)) return;
    hundred.value += out.last.value;
    hundred.end = out.removeLast().end;
  }

  /// "خمسة" or "مية وخمسة" then "وعشرين", or "مية" then "وعشرة": one number. "عشرة وتمانية" stays two (reps per set).
  static ReportToken? _sumWith(List<ReportToken> out, ReportToken next) {
    if (out.isEmpty || !next.spelled || next.particle != 'و' || !out.last.spelled) return null;
    final last = out.last;
    final units = last.value % 100;
    final unitAndTens = units > 0 && units < 10 && next.value >= 20 && next.value < 100;
    final hundredAndRest = _isHundreds(last.value) && next.value < 100;
    return unitAndTens || hundredAndRest ? last : null;
  }

  static bool _isHundreds(double value) => value >= 100 && value % 100 == 0;

  /// "7 ونص", "7 كيلو ونص" or "7 وربع".
  static ReportToken? _partOf(List<ReportToken> out, ReportToken next) {
    if (!_andPart.containsKey(next.word) || out.isEmpty) return null;
    if (out.last.isNumber) return out.last;
    if (!_kilo.contains(out.last.word) || out.length < 2) return null;
    final before = out[out.length - 2];
    return before.isNumber ? before : null;
  }
}
