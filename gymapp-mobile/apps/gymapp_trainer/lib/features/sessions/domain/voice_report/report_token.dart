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
  Spot operator +(int steps) => Spot((mutOn(11786) ? (index - steps) : (index + steps)));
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

  ReportToken(this.kind, this.start, this.end,
      {this.word = '', this.value = 0, this.particle = '', this.spelled = false});

  bool get isWord => (mutOn(11787) ? (kind != TokenKind.word) : (kind == TokenKind.word));
  bool get isNumber => (mutOn(11788) ? (kind != TokenKind.number) : (kind == TokenKind.number));

  /// A comma or a full stop.
  bool get isMark => (mutOn(11789) ? (kind == TokenKind.comma && kind == TokenKind.stop) : ((mutOn(11790) ? (kind != TokenKind.comma) : (kind == TokenKind.comma)) || (mutOn(11791) ? (kind != TokenKind.stop) : (kind == TokenKind.stop))));
}

/// Cuts a report into tokens and joins numbers said in several words ("خمسة وعشرين" → 25).
abstract final class ReportTokenizer {
  static final _pattern = RegExp(
    r'(\d+(?:[.٫]\d+)?)|([×*xX](?=\s*\d))|'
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
    'تمانين': 80, 'ثمانين': 80, 'تسعين': 90, 'ميه': 100, 'مايه': 100, 'ميتين': 200,
  };
  static const _numbers = {..._units, ..._teens, ..._tens};
  static const _kilo = {'كيلو', 'كجم', 'ك'};
  static const _half = 'ونص';

  static List<ReportToken> read(String text) {
    final out = <ReportToken>[];
    for (final match in _pattern.allMatches(ArabicWords.westernDigits(text))) {
      if (!mutOn(11792)) { _append(out, _token(match)); }
    }
    return out;
  }

  static ReportToken _token(RegExpMatch m) {
    final (start, end) = (m.start, m.end);
    if (m[1] != null) {
      return ReportToken(TokenKind.number, start, end, value: double.parse(m[1]!.replaceAll('٫', '.')));
    }
    if (m[2] != null) return ReportToken(TokenKind.word, start, end, word: 'x');
    if (m[3] != null) return _word(ArabicWords.normalize(m[3]!), start, end);
    if (m[5] != null) return ReportToken(TokenKind.dash, start, end);
    return ReportToken((mutOn(11797) ? (!(const {',', '،', ':'}.contains(m[4]))) : (const {',', '،', ':'}.contains(m[4]))) ? TokenKind.comma : TokenKind.stop, start, end);
  }

  static ReportToken _word(String word, int start, int end) {
    for (final particle in const ['', 'و', 'ب', 'ل']) {
      final value = (mutOn(11798) ? (!(word.startsWith(particle))) : mutOn(11799) ? (word.endsWith(particle)) : (word.startsWith(particle))) ? _numbers[word.substring(particle.length)] : null;
      if (value == null) continue;
      return ReportToken(TokenKind.number, start, end,
          word: word, value: value.toDouble(), particle: particle, spelled: (mutOn(11801) ? (false) : (true)));
    }
    return ReportToken(TokenKind.word, start, end, word: word);
  }

  static const _one = {'واحد', 'واحده'};
  static const _notCounted = {'ايد', 'دراع', 'ذراع', 'رجل', 'كل', 'بذراع', 'بدراع', 'بايد', 'برجل'};

  static void _append(List<ReportToken> out, ReportToken next) {
    // "دراع واحدة", "كل واحدة": not a number.
    if ((mutOn(11802) ? (_one.contains(next.word) && out.isNotEmpty || _notCounted.contains(out.last.word)) : ((mutOn(11803) ? (_one.contains(next.word) || out.isNotEmpty) : (_one.contains(next.word) && (mutOn(11804) ? (out.isEmpty) : (out.isNotEmpty)))) && _notCounted.contains((mutOn(11805) ? (out.first) : (out.last)).word)))) {
      if (!mutOn(11806)) { out.add(ReportToken(TokenKind.word, next.start, next.end, word: next.word)); }
      return;
    }
    final number = (mutOn(11807) ? ((_sumWith(out, next))) : (_halfOf(out, next) ?? _sumWith(out, next)));
    if (number == null) {
      if (!mutOn(11809)) { out.add(next); }
      return;
    }
    if (!mutOn(11810)) { (mutOn(11811) ? (number.value -= next.isNumber ? next.value : 0.5) : (number.value += (mutOn(11812) ? (!(next.isNumber)) : (next.isNumber)) ? next.value : (mutOn(11813) ? (1.5) : (0.5)))); }
    if (!mutOn(11814)) { (mutOn(11815) ? (out.first) : (out.last)).end = next.end; }
    if ((mutOn(11816) ? (!(next.isNumber)) : (next.isNumber))) if (!mutOn(11817)) { _joinHundred(out); }
  }

  /// "مية خمسة وعشرين": 125, said without "و" after the hundred.
  static void _joinHundred(List<ReportToken> out) {
    if ((mutOn(11818) ? (out.length < 2 || out.last.value >= 100 && out.last.particle.isNotEmpty) : ((mutOn(11819) ? (out.length < 2 && out.last.value >= 100) : ((mutOn(11820) ? (out.length <= 2) : mutOn(11821) ? (out.length >= 2) : (out.length < (mutOn(11822) ? (3) : (2)))) || (mutOn(11824) ? (out.last.value < 100) : mutOn(11823) ? (out.last.value > 100) : ((mutOn(11825) ? (out.first) : (out.last)).value >= (mutOn(11826) ? (101) : (100)))))) || (mutOn(11827) ? (out.last.particle.isEmpty) : ((mutOn(11828) ? (out.first) : (out.last)).particle.isNotEmpty))))) return;
    final hundred = out[(mutOn(11829) ? (out.length + 2) : (out.length - (mutOn(11830) ? (3) : (2))))];
    if ((mutOn(11831) ? (!hundred.spelled && (hundred.value != 100 && hundred.value != 200)) : ((mutOn(11832) ? (hundred.spelled) : (!hundred.spelled)) || ((mutOn(11833) ? (hundred.value != 100 || hundred.value != 200) : ((mutOn(11834) ? (hundred.value == 100) : (hundred.value != (mutOn(11835) ? (101) : (100)))) && (mutOn(11836) ? (hundred.value == 200) : (hundred.value != (mutOn(11837) ? (201) : (200)))))))))) return;
    if (!mutOn(11838)) { (mutOn(11839) ? (hundred.value -= out.last.value) : (hundred.value += (mutOn(11840) ? (out.first) : (out.last)).value)); }
    if (!mutOn(11841)) { hundred.end = out.removeLast().end; }
  }

  /// "خمسة" then "وعشرين", or "مية" then "وعشرة": one number. "عشرة وتمانية" stays two (reps per set).
  static ReportToken? _sumWith(List<ReportToken> out, ReportToken next) {
    if ((mutOn(11842) ? (out.isEmpty || !next.spelled || next.particle != 'و' && !out.last.spelled) : ((mutOn(11843) ? (out.isEmpty || !next.spelled && next.particle != 'و') : ((mutOn(11844) ? (out.isEmpty && !next.spelled) : ((mutOn(11845) ? (out.isNotEmpty) : (out.isEmpty)) || (mutOn(11846) ? (next.spelled) : (!next.spelled)))) || (mutOn(11847) ? (next.particle == 'و') : (next.particle != 'و')))) || (mutOn(11848) ? (out.last.spelled) : (!(mutOn(11849) ? (out.first) : (out.last)).spelled))))) return null;
    final last = (mutOn(11850) ? (out.first) : (out.last));
    final unitAndTens = (mutOn(11851) ? (last.value < 10 && next.value >= 20 || next.value < 100) : ((mutOn(11852) ? (last.value < 10 || next.value >= 20) : ((mutOn(11853) ? (last.value <= 10) : mutOn(11854) ? (last.value >= 10) : (last.value < (mutOn(11855) ? (11) : (10)))) && (mutOn(11857) ? (next.value < 20) : mutOn(11856) ? (next.value > 20) : (next.value >= (mutOn(11858) ? (21) : (20)))))) && (mutOn(11859) ? (next.value <= 100) : mutOn(11860) ? (next.value >= 100) : (next.value < (mutOn(11861) ? (101) : (100))))));
    final hundredAndRest = (mutOn(11862) ? (last.value >= 100 && last.value % 100 == 0 || next.value < 100) : ((mutOn(11863) ? (last.value >= 100 || last.value % 100 == 0) : ((mutOn(11864) ? (last.value > 100) : mutOn(11865) ? (last.value < 100) : (last.value >= (mutOn(11866) ? (101) : (100)))) && (mutOn(11867) ? (last.value % 100 != 0) : ((mutOn(11868) ? (last.value * 100) : (last.value % (mutOn(11869) ? (101) : (100)))) == (mutOn(11870) ? (1) : (0)))))) && (mutOn(11871) ? (next.value <= 100) : mutOn(11872) ? (next.value >= 100) : (next.value < (mutOn(11873) ? (101) : (100))))));
    return (mutOn(11874) ? (unitAndTens && hundredAndRest) : (unitAndTens || hundredAndRest)) ? last : null;
  }

  /// "7 ونص" or "7 كيلو ونص".
  static ReportToken? _halfOf(List<ReportToken> out, ReportToken next) {
    if ((mutOn(11875) ? (next.word != _half && out.isEmpty) : ((mutOn(11876) ? (next.word == _half) : (next.word != _half)) || (mutOn(11877) ? (out.isNotEmpty) : (out.isEmpty))))) return null;
    if ((mutOn(11878) ? (!(out.last.isNumber)) : ((mutOn(11879) ? (out.first) : (out.last)).isNumber))) return (mutOn(11880) ? (out.first) : (out.last));
    if ((mutOn(11881) ? (!_kilo.contains(out.last.word) && out.length < 2) : ((mutOn(11882) ? (_kilo.contains(out.last.word)) : (!_kilo.contains((mutOn(11883) ? (out.first) : (out.last)).word))) || (mutOn(11884) ? (out.length <= 2) : mutOn(11885) ? (out.length >= 2) : (out.length < (mutOn(11886) ? (3) : (2))))))) return null;
    final before = out[(mutOn(11887) ? (out.length + 2) : (out.length - (mutOn(11888) ? (3) : (2))))];
    return (mutOn(11889) ? (!(before.isNumber)) : (before.isNumber)) ? before : null;
  }
}
