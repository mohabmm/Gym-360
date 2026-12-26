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
  Spot operator +(int steps) => Spot((mutOn(11737) ? (index - steps) : (index + steps)));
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

  bool get isWord => (mutOn(11738) ? (kind != TokenKind.word) : (kind == TokenKind.word));
  bool get isNumber => (mutOn(11739) ? (kind != TokenKind.number) : (kind == TokenKind.number));

  /// A comma or a full stop.
  bool get isMark => (mutOn(11740) ? (kind == TokenKind.comma && kind == TokenKind.stop) : ((mutOn(11741) ? (kind != TokenKind.comma) : (kind == TokenKind.comma)) || (mutOn(11742) ? (kind != TokenKind.stop) : (kind == TokenKind.stop))));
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
      if (!mutOn(11743)) { _append(out, _token(match)); }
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
    return ReportToken((mutOn(11748) ? (!(const {',', '،', ':'}.contains(m[4]))) : (const {',', '،', ':'}.contains(m[4]))) ? TokenKind.comma : TokenKind.stop, start, end);
  }

  static ReportToken _word(String word, int start, int end) {
    for (final particle in const ['', 'و', 'ب', 'ل']) {
      final value = (mutOn(11749) ? (!(word.startsWith(particle))) : mutOn(11750) ? (word.endsWith(particle)) : (word.startsWith(particle))) ? _numbers[word.substring(particle.length)] : null;
      if (value == null) continue;
      return ReportToken(TokenKind.number, start, end,
          word: word, value: value.toDouble(), particle: particle, spelled: (mutOn(11752) ? (false) : (true)));
    }
    return ReportToken(TokenKind.word, start, end, word: word);
  }

  static const _one = {'واحد', 'واحده'};
  static const _notCounted = {'ايد', 'دراع', 'ذراع', 'رجل', 'كل', 'بذراع', 'بدراع', 'بايد', 'برجل'};

  static void _append(List<ReportToken> out, ReportToken next) {
    // "دراع واحدة", "كل واحدة": not a number.
    if ((mutOn(11753) ? (_one.contains(next.word) && out.isNotEmpty || _notCounted.contains(out.last.word)) : ((mutOn(11754) ? (_one.contains(next.word) || out.isNotEmpty) : (_one.contains(next.word) && (mutOn(11755) ? (out.isEmpty) : (out.isNotEmpty)))) && _notCounted.contains((mutOn(11756) ? (out.first) : (out.last)).word)))) {
      if (!mutOn(11757)) { out.add(ReportToken(TokenKind.word, next.start, next.end, word: next.word)); }
      return;
    }
    final number = (mutOn(11758) ? ((_sumWith(out, next))) : (_halfOf(out, next) ?? _sumWith(out, next)));
    if (number == null) {
      if (!mutOn(11760)) { out.add(next); }
      return;
    }
    if (!mutOn(11761)) { (mutOn(11762) ? (number.value -= next.isNumber ? next.value : 0.5) : (number.value += (mutOn(11763) ? (!(next.isNumber)) : (next.isNumber)) ? next.value : (mutOn(11764) ? (1.5) : (0.5)))); }
    if (!mutOn(11765)) { (mutOn(11766) ? (out.first) : (out.last)).end = next.end; }
  }

  /// "خمسة" then "وعشرين", or "مية" then "وعشرة": one number. "عشرة وتمانية" stays two (reps per set).
  static ReportToken? _sumWith(List<ReportToken> out, ReportToken next) {
    if ((mutOn(11767) ? (out.isEmpty || !next.spelled || next.particle != 'و' && !out.last.spelled) : ((mutOn(11768) ? (out.isEmpty || !next.spelled && next.particle != 'و') : ((mutOn(11769) ? (out.isEmpty && !next.spelled) : ((mutOn(11770) ? (out.isNotEmpty) : (out.isEmpty)) || (mutOn(11771) ? (next.spelled) : (!next.spelled)))) || (mutOn(11772) ? (next.particle == 'و') : (next.particle != 'و')))) || (mutOn(11773) ? (out.last.spelled) : (!(mutOn(11774) ? (out.first) : (out.last)).spelled))))) return null;
    final last = (mutOn(11775) ? (out.first) : (out.last));
    final unitAndTens = (mutOn(11776) ? (last.value < 10 && next.value >= 20 || next.value < 100) : ((mutOn(11777) ? (last.value < 10 || next.value >= 20) : ((mutOn(11778) ? (last.value <= 10) : mutOn(11779) ? (last.value >= 10) : (last.value < (mutOn(11780) ? (11) : (10)))) && (mutOn(11781) ? (next.value > 20) : mutOn(11782) ? (next.value < 20) : (next.value >= (mutOn(11783) ? (21) : (20)))))) && (mutOn(11784) ? (next.value <= 100) : mutOn(11785) ? (next.value >= 100) : (next.value < (mutOn(11786) ? (101) : (100))))));
    final hundredAndRest = (mutOn(11787) ? (last.value >= 100 && last.value % 100 == 0 || next.value < 100) : ((mutOn(11788) ? (last.value >= 100 || last.value % 100 == 0) : ((mutOn(11789) ? (last.value > 100) : mutOn(11790) ? (last.value < 100) : (last.value >= (mutOn(11791) ? (101) : (100)))) && (mutOn(11792) ? (last.value % 100 != 0) : ((mutOn(11793) ? (last.value * 100) : (last.value % (mutOn(11794) ? (101) : (100)))) == (mutOn(11795) ? (1) : (0)))))) && (mutOn(11796) ? (next.value <= 100) : mutOn(11797) ? (next.value >= 100) : (next.value < (mutOn(11798) ? (101) : (100))))));
    return (mutOn(11799) ? (unitAndTens && hundredAndRest) : (unitAndTens || hundredAndRest)) ? last : null;
  }

  /// "7 ونص" or "7 كيلو ونص".
  static ReportToken? _halfOf(List<ReportToken> out, ReportToken next) {
    if ((mutOn(11800) ? (next.word != _half && out.isEmpty) : ((mutOn(11801) ? (next.word == _half) : (next.word != _half)) || (mutOn(11802) ? (out.isNotEmpty) : (out.isEmpty))))) return null;
    if ((mutOn(11803) ? (!(out.last.isNumber)) : ((mutOn(11804) ? (out.first) : (out.last)).isNumber))) return (mutOn(11805) ? (out.first) : (out.last));
    if ((mutOn(11806) ? (!_kilo.contains(out.last.word) && out.length < 2) : ((mutOn(11807) ? (_kilo.contains(out.last.word)) : (!_kilo.contains((mutOn(11808) ? (out.first) : (out.last)).word))) || (mutOn(11809) ? (out.length <= 2) : mutOn(11810) ? (out.length >= 2) : (out.length < (mutOn(11811) ? (3) : (2))))))) return null;
    final before = out[(mutOn(11812) ? (out.length + 2) : (out.length - (mutOn(11813) ? (3) : (2))))];
    return (mutOn(11814) ? (!(before.isNumber)) : (before.isNumber)) ? before : null;
  }
}
