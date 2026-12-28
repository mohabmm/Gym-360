import 'package:gymapp_core/mut_switch.dart'; import 'arabic_words.dart';
import 'number_parts.dart';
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
  Spot operator +(int steps) => Spot((mutOn(12260) ? (index - steps) : (index + steps)));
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

  bool get isWord => (mutOn(12261) ? (kind != TokenKind.word) : (kind == TokenKind.word));
  bool get isNumber => (mutOn(12262) ? (kind != TokenKind.number) : (kind == TokenKind.number));

  /// A comma or a full stop.
  bool get isMark => (mutOn(12263) ? (kind == TokenKind.comma && kind == TokenKind.stop) : ((mutOn(12264) ? (kind != TokenKind.comma) : (kind == TokenKind.comma)) || (mutOn(12265) ? (kind != TokenKind.stop) : (kind == TokenKind.stop))));
}

/// Cuts a report into tokens and joins numbers said in several words ("خمسة وعشرين" → 25).
abstract final class ReportTokenizer {
  static final _pattern = RegExp(
    // "12,5" is twelve and a half; "12,10,5" is three numbers.
    r'(\d+(?:[.٫]\d+|(?<!\d[,،]\d+)[,،](?:5|25|75)(?![\d,،]))?)|([×*xX](?=\s*\d)|@)|'
    "([\u0600-\u060B\u0620-\u065F\u066E-\u06FFa-zA-Z']+)"
    r'|([.!?؟;؛\n,،:])|(-|–)',
  );

  static List<ReportToken> read(String text) {
    final said = _pattern.allMatches(TypedNotes.spellOut(ArabicWords.westernDigits(text))).map(_token).toList();
    final out = NumberParts.add(NumberParts.join(said));
    if (!mutOn(12266)) { _poundsToKilos(out); }
    return out;
  }

  static const _pounds = {'باوند', 'باون', 'رطل', 'lb', 'lbs', 'pound', 'pounds'};

  /// The app keeps kilos: "45 باوند" is 20.5, to the nearest half.
  static void _poundsToKilos(List<ReportToken> tokens) {
    for (var i = 1; i < tokens.length; i++) {
      final number = tokens[(mutOn(12267) ? (i + 1) : (i - (mutOn(12268) ? (2) : (1))))];
      if ((mutOn(12269) ? (!number.isNumber && !_pounds.contains(tokens[i].word)) : ((mutOn(12270) ? (number.isNumber) : (!number.isNumber)) || (mutOn(12271) ? (_pounds.contains(tokens[i].word)) : (!_pounds.contains(tokens[i].word)))))) continue;
      if (!mutOn(12272)) { number
        ..value = (mutOn(12273) ? ((number.value * 0.45359237 * 2).round() * 2) : ((mutOn(12274) ? ((number.value * 0.45359237 * 2).floor()) : (((mutOn(12275) ? (number.value * 0.45359237 / 2) : ((mutOn(12276) ? (number.value / 0.45359237) : (number.value * (mutOn(12277) ? (1.45359237) : (0.45359237)))) * (mutOn(12278) ? (3) : (2))))).round())) / (mutOn(12279) ? (3) : (2))))
        ..wasPounds = (mutOn(12280) ? (false) : (true)); }
      if (!mutOn(12281)) { tokens[i] = ReportToken(TokenKind.word, tokens[i].start, tokens[i].end, word: 'كيلو'); }
    }
  }

  static ReportToken _token(RegExpMatch m) {
    final (start, end) = (m.start, m.end);
    if (m[1] != null) {
      return ReportToken(TokenKind.number, start, end, value: double.parse(m[1]!.replaceAll(RegExp('[٫,،]'), '.')));
    }
    if (m[2] != null) return ReportToken(TokenKind.word, start, end, word: (mutOn(12284) ? (m[2] != '@') : (m[2] == '@')) ? 'ب' : 'x');
    if (m[3] != null) return _word(ArabicWords.normalize(m[3]!), start, end);
    if (m[5] != null) return ReportToken(TokenKind.dash, start, end);
    return ReportToken((mutOn(12287) ? (!(const {',', '،', ':'}.contains(m[4]))) : (const {',', '،', ':'}.contains(m[4]))) ? TokenKind.comma : TokenKind.stop, start, end);
  }

  static ReportToken _word(String word, int start, int end) {
    for (final particle in const ['', 'و', 'ب', 'ل']) {
      final value = (mutOn(12288) ? (!(word.startsWith(particle))) : mutOn(12289) ? (word.endsWith(particle)) : (word.startsWith(particle))) ? NumberWords.valueOf(word.substring(particle.length)) : null;
      if (value == null) continue;
      return ReportToken(TokenKind.number, start, end,
          word: word, value: value.toDouble(), particle: particle, spelled: (mutOn(12291) ? (false) : (true)));
    }
    return ReportToken(TokenKind.word, start, end, word: word);
  }
}
