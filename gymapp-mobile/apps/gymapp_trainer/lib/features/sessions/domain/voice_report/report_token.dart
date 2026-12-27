import 'package:gymapp_core/mut_switch.dart'; import 'arabic_words.dart';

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
  Spot operator +(int steps) => Spot((mutOn(11925) ? (index - steps) : (index + steps)));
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

  bool get isWord => (mutOn(11926) ? (kind != TokenKind.word) : (kind == TokenKind.word));
  bool get isNumber => (mutOn(11927) ? (kind != TokenKind.number) : (kind == TokenKind.number));

  /// A comma or a full stop.
  bool get isMark => (mutOn(11928) ? (kind == TokenKind.comma && kind == TokenKind.stop) : ((mutOn(11929) ? (kind != TokenKind.comma) : (kind == TokenKind.comma)) || (mutOn(11930) ? (kind != TokenKind.stop) : (kind == TokenKind.stop))));
}

/// Cuts a report into tokens and joins numbers said in several words ("خمسة وعشرين" → 25).
abstract final class ReportTokenizer {
  static final _pattern = RegExp(
    // "12,5" is twelve and a half; "12,10,5" is three numbers.
    r'(\d+(?:[.٫]\d+|(?<!\d[,،]\d+)[,،](?:5|25|75)(?![\d,،]))?)|([×*xX](?=\s*\d)|@)|'
    "([\u0600-\u060B\u0620-\u065F\u066E-\u06FFa-zA-Z']+)"
    r'|([.!?؟;؛\n,،:])|(-|–)',
  );

  static const _units = {
    'واحد': 1, 'واحده': 1, 'اتنين': 2, 'اثنين': 2, 'تلاته': 3, 'تلات': 3, 'تلت': 3, 'ثلاثه': 3, 'ثلاث': 3, //
    'اربعه': 4, 'اربع': 4, 'خمسه': 5, 'خمس': 5, 'سته': 6, 'ست': 6, 'سبعه': 7, 'سبع': 7, 'تمانيه': 8, //
    'تمنيه': 8, 'تمن': 8, 'تمان': 8, 'ثمانيه': 8, 'ثماني': 8, 'تسعه': 9, 'تسع': 9,
  };
  static const _teens = {
    'عشره': 10, 'عشر': 10, 'حداشر': 11, 'اتناشر': 12, 'اطناشر': 12, 'تلتاشر': 13, 'تلاتاشر': 13, //
    'اربعتاشر': 14, 'خمستاشر': 15, 'خمسطاشر': 15, 'ستاشر': 16, 'سطاشر': 16, 'سبعتاشر': 17, //
    'تمنتاشر': 18, 'تسعتاشر': 19,
  };
  static const _tens = {
    'عشرين': 20, 'تلاتين': 30, 'ثلاثين': 30, 'اربعين': 40, 'خمسين': 50, 'ستين': 60, 'سبعين': 70, //
    'تمانين': 80, 'ثمانين': 80, 'تسعين': 90, 'ميه': 100, 'مايه': 100, 'ميتين': 200, //
    'تلتميه': 300, 'تلتميت': 300, 'ربعميه': 400, 'ربعميت': 400, 'خمسميه': 500, 'خمسميت': 500,
  };
  static const _numbers = {..._units, ..._teens, ..._tens};
  static const _kilo = {'كيلو', 'كجم', 'ك'};
  static const _half = 'ونص';

  static List<ReportToken> read(String text) {
    final out = <ReportToken>[];
    for (final match in _pattern.allMatches(ArabicWords.westernDigits(text))) {
      if (!mutOn(11931)) { _append(out, _token(match)); }
    }
    if (!mutOn(11932)) { _poundsToKilos(out); }
    return out;
  }

  static const _pounds = {'باوند', 'باون', 'رطل', 'lb', 'lbs', 'pound', 'pounds'};

  /// The app keeps kilos: "45 باوند" is 20.5, to the nearest half.
  static void _poundsToKilos(List<ReportToken> tokens) {
    for (var i = 1; i < tokens.length; i++) {
      final number = tokens[(mutOn(11933) ? (i + 1) : (i - (mutOn(11934) ? (2) : (1))))];
      if ((mutOn(11935) ? (!number.isNumber && !_pounds.contains(tokens[i].word)) : ((mutOn(11936) ? (number.isNumber) : (!number.isNumber)) || (mutOn(11937) ? (_pounds.contains(tokens[i].word)) : (!_pounds.contains(tokens[i].word)))))) continue;
      if (!mutOn(11938)) { number
        ..value = (mutOn(11939) ? ((number.value * 0.45359237 * 2).round() * 2) : ((mutOn(11940) ? ((number.value * 0.45359237 * 2).floor()) : (((mutOn(11941) ? (number.value * 0.45359237 / 2) : ((mutOn(11942) ? (number.value / 0.45359237) : (number.value * (mutOn(11943) ? (1.45359237) : (0.45359237)))) * (mutOn(11944) ? (3) : (2))))).round())) / (mutOn(11945) ? (3) : (2))))
        ..wasPounds = (mutOn(11946) ? (false) : (true)); }
      if (!mutOn(11947)) { tokens[i] = ReportToken(TokenKind.word, tokens[i].start, tokens[i].end, word: 'كيلو'); }
    }
  }

  static ReportToken _token(RegExpMatch m) {
    final (start, end) = (m.start, m.end);
    if (m[1] != null) {
      return ReportToken(TokenKind.number, start, end, value: double.parse(m[1]!.replaceAll(RegExp('[٫,،]'), '.')));
    }
    if (m[2] != null) return ReportToken(TokenKind.word, start, end, word: (mutOn(11950) ? (m[2] != '@') : (m[2] == '@')) ? 'ب' : 'x');
    if (m[3] != null) return _word(ArabicWords.normalize(m[3]!), start, end);
    if (m[5] != null) return ReportToken(TokenKind.dash, start, end);
    return ReportToken((mutOn(11953) ? (!(const {',', '،', ':'}.contains(m[4]))) : (const {',', '،', ':'}.contains(m[4]))) ? TokenKind.comma : TokenKind.stop, start, end);
  }

  static ReportToken _word(String word, int start, int end) {
    for (final particle in const ['', 'و', 'ب', 'ل']) {
      final value = (mutOn(11955) ? (word.endsWith(particle)) : mutOn(11954) ? (!(word.startsWith(particle))) : (word.startsWith(particle))) ? _numbers[word.substring(particle.length)] : null;
      if (value == null) continue;
      return ReportToken(TokenKind.number, start, end,
          word: word, value: value.toDouble(), particle: particle, spelled: (mutOn(11957) ? (false) : (true)));
    }
    return ReportToken(TokenKind.word, start, end, word: word);
  }

  static const _one = {'واحد', 'واحده'};
  static const _notCounted = {'ايد', 'دراع', 'ذراع', 'رجل', 'كل', 'بذراع', 'بدراع', 'بايد', 'برجل'};

  static void _append(List<ReportToken> out, ReportToken next) {
    // "دراع واحدة", "كل واحدة": not a number.
    if ((mutOn(11958) ? (_one.contains(next.word) && out.isNotEmpty || _notCounted.contains(out.last.word)) : ((mutOn(11959) ? (_one.contains(next.word) || out.isNotEmpty) : (_one.contains(next.word) && (mutOn(11960) ? (out.isEmpty) : (out.isNotEmpty)))) && _notCounted.contains((mutOn(11961) ? (out.first) : (out.last)).word)))) {
      if (!mutOn(11962)) { out.add(ReportToken(TokenKind.word, next.start, next.end, word: next.word)); }
      return;
    }
    final number = (mutOn(11963) ? ((_sumWith(out, next))) : (_halfOf(out, next) ?? _sumWith(out, next)));
    if (number == null) {
      if (!mutOn(11965)) { out.add(next); }
      return;
    }
    if (!mutOn(11966)) { (mutOn(11967) ? (number.value -= next.isNumber ? next.value : 0.5) : (number.value += (mutOn(11968) ? (!(next.isNumber)) : (next.isNumber)) ? next.value : (mutOn(11969) ? (1.5) : (0.5)))); }
    if (!mutOn(11970)) { (mutOn(11971) ? (out.first) : (out.last)).end = next.end; }
    if ((mutOn(11972) ? (!(next.isNumber)) : (next.isNumber))) if (!mutOn(11973)) { _joinHundred(out); }
  }

  /// "مية خمسة وعشرين": 125, said without "و" after the hundred.
  static void _joinHundred(List<ReportToken> out) {
    if ((mutOn(11974) ? (out.length < 2 || out.last.value >= 100 && out.last.particle.isNotEmpty) : ((mutOn(11975) ? (out.length < 2 && out.last.value >= 100) : ((mutOn(11976) ? (out.length <= 2) : mutOn(11977) ? (out.length >= 2) : (out.length < (mutOn(11978) ? (3) : (2)))) || (mutOn(11979) ? (out.last.value > 100) : mutOn(11980) ? (out.last.value < 100) : ((mutOn(11981) ? (out.first) : (out.last)).value >= (mutOn(11982) ? (101) : (100)))))) || (mutOn(11983) ? (out.last.particle.isEmpty) : ((mutOn(11984) ? (out.first) : (out.last)).particle.isNotEmpty))))) return;
    final hundred = out[(mutOn(11985) ? (out.length + 2) : (out.length - (mutOn(11986) ? (3) : (2))))];
    if ((mutOn(11987) ? (!hundred.spelled && !_isHundreds(hundred.value)) : ((mutOn(11988) ? (hundred.spelled) : (!hundred.spelled)) || (mutOn(11989) ? (_isHundreds(hundred.value)) : (!_isHundreds(hundred.value)))))) return;
    if (!mutOn(11990)) { (mutOn(11991) ? (hundred.value -= out.last.value) : (hundred.value += (mutOn(11992) ? (out.first) : (out.last)).value)); }
    if (!mutOn(11993)) { hundred.end = out.removeLast().end; }
  }

  /// "خمسة" or "مية وخمسة" then "وعشرين", or "مية" then "وعشرة": one number. "عشرة وتمانية" stays two (reps per set).
  static ReportToken? _sumWith(List<ReportToken> out, ReportToken next) {
    if ((mutOn(11994) ? (out.isEmpty || !next.spelled || next.particle != 'و' && !out.last.spelled) : ((mutOn(11995) ? (out.isEmpty || !next.spelled && next.particle != 'و') : ((mutOn(11996) ? (out.isEmpty && !next.spelled) : ((mutOn(11997) ? (out.isNotEmpty) : (out.isEmpty)) || (mutOn(11998) ? (next.spelled) : (!next.spelled)))) || (mutOn(11999) ? (next.particle == 'و') : (next.particle != 'و')))) || (mutOn(12000) ? (out.last.spelled) : (!(mutOn(12001) ? (out.first) : (out.last)).spelled))))) return null;
    final last = (mutOn(12002) ? (out.first) : (out.last));
    final units = (mutOn(12003) ? (last.value * 100) : (last.value % (mutOn(12004) ? (101) : (100))));
    final unitAndTens = (mutOn(12005) ? (units > 0 && units < 10 && next.value >= 20 || next.value < 100) : ((mutOn(12006) ? (units > 0 && units < 10 || next.value >= 20) : ((mutOn(12007) ? (units > 0 || units < 10) : ((mutOn(12009) ? (units <= 0) : mutOn(12008) ? (units >= 0) : (units > (mutOn(12010) ? (1) : (0)))) && (mutOn(12011) ? (units <= 10) : mutOn(12012) ? (units >= 10) : (units < (mutOn(12013) ? (11) : (10)))))) && (mutOn(12014) ? (next.value > 20) : mutOn(12015) ? (next.value < 20) : (next.value >= (mutOn(12016) ? (21) : (20)))))) && (mutOn(12017) ? (next.value <= 100) : mutOn(12018) ? (next.value >= 100) : (next.value < (mutOn(12019) ? (101) : (100))))));
    final hundredAndRest = (mutOn(12020) ? (_isHundreds(last.value) || next.value < 100) : (_isHundreds(last.value) && (mutOn(12022) ? (next.value >= 100) : mutOn(12021) ? (next.value <= 100) : (next.value < (mutOn(12023) ? (101) : (100))))));
    return (mutOn(12024) ? (unitAndTens && hundredAndRest) : (unitAndTens || hundredAndRest)) ? last : null;
  }

  static bool _isHundreds(double value) => (mutOn(12025) ? (value >= 100 || value % 100 == 0) : ((mutOn(12026) ? (value > 100) : mutOn(12027) ? (value < 100) : (value >= (mutOn(12028) ? (101) : (100)))) && (mutOn(12029) ? (value % 100 != 0) : ((mutOn(12030) ? (value * 100) : (value % (mutOn(12031) ? (101) : (100)))) == (mutOn(12032) ? (1) : (0))))));

  /// "7 ونص" or "7 كيلو ونص".
  static ReportToken? _halfOf(List<ReportToken> out, ReportToken next) {
    if ((mutOn(12033) ? (next.word != _half && out.isEmpty) : ((mutOn(12034) ? (next.word == _half) : (next.word != _half)) || (mutOn(12035) ? (out.isNotEmpty) : (out.isEmpty))))) return null;
    if ((mutOn(12036) ? (!(out.last.isNumber)) : ((mutOn(12037) ? (out.first) : (out.last)).isNumber))) return (mutOn(12038) ? (out.first) : (out.last));
    if ((mutOn(12039) ? (!_kilo.contains(out.last.word) && out.length < 2) : ((mutOn(12040) ? (_kilo.contains(out.last.word)) : (!_kilo.contains((mutOn(12041) ? (out.first) : (out.last)).word))) || (mutOn(12042) ? (out.length <= 2) : mutOn(12043) ? (out.length >= 2) : (out.length < (mutOn(12044) ? (3) : (2))))))) return null;
    final before = out[(mutOn(12045) ? (out.length + 2) : (out.length - (mutOn(12046) ? (3) : (2))))];
    return (mutOn(12047) ? (!(before.isNumber)) : (before.isNumber)) ? before : null;
  }
}
