import 'number_words.dart';
import 'report_token.dart';

/// Numbers said in several words: "خمسة وعشرين" is 25, "مية خمسة وعشرين" 125, "7 كيلو ونص" 7.5.
abstract final class NumberParts {
  static const _kilo = {'كيلو', 'كجم', 'ك'};

  /// What is said after the whole kilos: "7 ونص".
  static const _andPart = {'ونص': 0.5, 'ونصف': 0.5, 'وربع': 0.25};

  /// "3 في 10 ونص ساعة مشاية": the half is the hour's.
  static const _timeUnits = {'ساعه', 'دقيقه'};

  static const _grams = {'جرام', 'غرام', 'جراما', 'غراما', 'جرامات', 'غرامات'};

  /// One word written as two: "خمسة و عشرين" is "خمسة وعشرين", "خمسة عشر" is 15, "كيلو جرام" is "كيلوجرام".
  static List<ReportToken> join(List<ReportToken> tokens) {
    final out = <ReportToken>[];
    for (final (i, token) in tokens.indexed) {
      final last = out.lastOrNull;
      final asOne = last == null ? null : _withAnd(last, token) ?? _teen(last, token, tokens.elementAtOrNull(i + 1)?.word);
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
  static ReportToken? _teen(ReportToken unit, ReportToken ten, String? next) {
    if (_manyReps.contains(next)) return null;
    for (final particle in const ['', 'و', 'ب', 'ل']) {
      final value = unit.word.startsWith(particle) ? NumberWords.teen(unit.word.substring(particle.length), ten.word) : null;
      if (value == null) continue;
      return ReportToken(TokenKind.number, unit.start, ten.end,
          word: unit.word, value: value.toDouble(), particle: particle, spelled: true);
    }
    return null;
  }

  /// Adds what is said after a number to it: "خمسة" and "وعشرين", "7" and "ونص".
  static List<ReportToken> add(List<ReportToken> tokens) {
    final out = <ReportToken>[];
    for (final (i, token) in tokens.indexed) {
      final isPartOfTime = _andPart.containsKey(token.word) && _timeUnits.contains(tokens.elementAtOrNull(i + 1)?.word);
      isPartOfTime ? out.add(token) : _addTo(out, token);
    }
    return out;
  }

  static const _one = {'واحد', 'واحده'};
  static const _notCounted = {'ايد', 'دراع', 'ذراع', 'رجل', 'كل', 'بذراع', 'بدراع', 'بايد', 'برجل'};

  static void _addTo(List<ReportToken> out, ReportToken next) {
    // "دراع واحدة", "كل واحدة": not a number.
    if (_one.contains(next.word) && _notCounted.contains(out.lastOrNull?.word)) {
      out.add(ReportToken(TokenKind.word, next.start, next.end, word: next.word));
      return;
    }
    final number = _partOf(out, next) ?? _sumWith(out.lastOrNull, next);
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
    if (out.length < 2) return;
    final (hundred, rest) = (out[out.length - 2], out.last);
    if (!_isSpelledHundred(hundred) || !_isRestOfHundred(rest)) return;
    hundred.value += rest.value;
    hundred.end = out.removeLast().end;
  }

  static bool _isSpelledHundred(ReportToken token) => token.spelled && _isHundreds(token.value);
  static bool _isRestOfHundred(ReportToken token) => token.value < 100 && token.particle.isEmpty;

  /// "خمسة" or "مية وخمسة" then "وعشرين", or "مية" then "وعشرة": one number. "عشرة وتمانية" stays two (reps per set).
  static ReportToken? _sumWith(ReportToken? last, ReportToken next) {
    if (last == null || !_isSpelledAnd(next)) return null;
    return last.spelled && _goesOn(last.value, next.value) ? last : null;
  }

  static bool _isSpelledAnd(ReportToken token) => token.spelled && token.particle == 'و';

  static bool _goesOn(double said, double more) {
    if (more >= 100) return false;
    return _isHundreds(said) || (_endsInUnits(said) && more >= 20);
  }

  static bool _endsInUnits(double value) => value % 100 > 0 && value % 100 < 10;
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
