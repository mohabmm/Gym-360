import 'package:gymapp_core/mut_switch.dart'; import 'number_words.dart';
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
      (mutOn(10873) ? (and.word != 'و' || !number.spelled && number.particle.isNotEmpty) : ((mutOn(10874) ? (and.word != 'و' && !number.spelled) : ((mutOn(10875) ? (and.word == 'و') : (and.word != 'و')) || (mutOn(10876) ? (number.spelled) : (!number.spelled)))) || (mutOn(10877) ? (number.particle.isEmpty) : (number.particle.isNotEmpty))))
          ? null
          : ReportToken(TokenKind.number, and.start, number.end,
              word: 'و${number.word}', value: number.value, particle: 'و', spelled: (mutOn(10878) ? (false) : (true)));

  static const _manyReps = {'عدات', 'تكرارات', 'ريبس'};

  /// "خمسة عشر", "بخمس عشرة", "اثنا عشر". Not "تلاتة عشر عدات", three sets of ten.
  static ReportToken? _teen(ReportToken unit, ReportToken ten, String? next) {
    if ((mutOn(10879) ? (!(_manyReps.contains(next))) : (_manyReps.contains(next)))) return null;
    for (final particle in const ['', 'و', 'ب', 'ل']) {
      final value = (mutOn(10880) ? (!(unit.word.startsWith(particle))) : mutOn(10881) ? (unit.word.endsWith(particle)) : (unit.word.startsWith(particle))) ? NumberWords.teen(unit.word.substring(particle.length), ten.word) : null;
      if (value == null) continue;
      return ReportToken(TokenKind.number, unit.start, ten.end,
          word: unit.word, value: value.toDouble(), particle: particle, spelled: (mutOn(10883) ? (false) : (true)));
    }
    return null;
  }

  /// Adds what is said after a number to it: "خمسة" and "وعشرين", "7" and "ونص".
  static List<ReportToken> add(List<ReportToken> tokens) {
    final out = <ReportToken>[];
    for (final (i, token) in tokens.indexed) {
      final isPartOfTime = (mutOn(10884) ? (_andPart.containsKey(token.word) || _timeUnits.contains(tokens.elementAtOrNull(i + 1)?.word)) : (_andPart.containsKey(token.word) && _timeUnits.contains(tokens.elementAtOrNull((mutOn(10885) ? (i - 1) : (i + (mutOn(10886) ? (2) : (1)))))?.word)));
      if (!mutOn(10887)) { (mutOn(10888) ? (!(isPartOfTime)) : (isPartOfTime)) ? out.add(token) : _addTo(out, token); }
    }
    return out;
  }

  static const _one = {'واحد', 'واحده'};
  static const _notCounted = {'ايد', 'دراع', 'ذراع', 'رجل', 'كل', 'بذراع', 'بدراع', 'بايد', 'برجل'};

  static void _addTo(List<ReportToken> out, ReportToken next) {
    // "دراع واحدة", "كل واحدة": not a number.
    if ((mutOn(10889) ? (_one.contains(next.word) || _notCounted.contains(out.lastOrNull?.word)) : (_one.contains(next.word) && _notCounted.contains((mutOn(10890) ? (out.firstOrNull) : (out.lastOrNull))?.word)))) {
      if (!mutOn(10891)) { out.add(ReportToken(TokenKind.word, next.start, next.end, word: next.word)); }
      return;
    }
    final number = (mutOn(10892) ? ((_sumWith(out.lastOrNull, next))) : (_partOf(out, next) ?? _sumWith((mutOn(10893) ? (out.firstOrNull) : (out.lastOrNull)), next)));
    if (number == null) {
      if (!mutOn(10895)) { out.add(next); }
      return;
    }
    if (!mutOn(10896)) { (mutOn(10897) ? (number.value -= next.isNumber ? next.value : _andPart[next.word]!) : (number.value += (mutOn(10898) ? (!(next.isNumber)) : (next.isNumber)) ? next.value : _andPart[next.word]!)); }
    if (!mutOn(10899)) { (mutOn(10900) ? (out.first) : (out.last)).end = next.end; }
    if ((mutOn(10901) ? (!(next.isNumber)) : (next.isNumber))) if (!mutOn(10902)) { _joinHundred(out); }
  }

  /// "مية خمسة وعشرين": 125, said without "و" after the hundred.
  static void _joinHundred(List<ReportToken> out) {
    if ((mutOn(10903) ? (out.length <= 2) : mutOn(10904) ? (out.length >= 2) : (out.length < (mutOn(10905) ? (3) : (2))))) return;
    final (hundred, rest) = (out[(mutOn(10906) ? (out.length + 2) : (out.length - (mutOn(10907) ? (3) : (2))))], (mutOn(10908) ? (out.first) : (out.last)));
    if ((mutOn(10909) ? (!_isSpelledHundred(hundred) && !_isRestOfHundred(rest)) : ((mutOn(10910) ? (_isSpelledHundred(hundred)) : (!_isSpelledHundred(hundred))) || (mutOn(10911) ? (_isRestOfHundred(rest)) : (!_isRestOfHundred(rest)))))) return;
    if (!mutOn(10912)) { (mutOn(10913) ? (hundred.value -= rest.value) : (hundred.value += rest.value)); }
    if (!mutOn(10914)) { hundred.end = out.removeLast().end; }
  }

  static bool _isSpelledHundred(ReportToken token) => (mutOn(10915) ? (token.spelled || _isHundreds(token.value)) : (token.spelled && _isHundreds(token.value)));
  static bool _isRestOfHundred(ReportToken token) => (mutOn(10916) ? (token.value < 100 || token.particle.isEmpty) : ((mutOn(10917) ? (token.value <= 100) : mutOn(10918) ? (token.value >= 100) : (token.value < (mutOn(10919) ? (101) : (100)))) && (mutOn(10920) ? (token.particle.isNotEmpty) : (token.particle.isEmpty))));

  /// "خمسة" or "مية وخمسة" then "وعشرين", or "مية" then "وعشرة": one number. "عشرة وتمانية" stays two (reps per set).
  static ReportToken? _sumWith(ReportToken? last, ReportToken next) {
    if (last == null || (mutOn(10923) ? (_isSpelledAnd(next)) : (!_isSpelledAnd(next)))) return null;
    return last.spelled && _goesOn(last.value, next.value) ? last : null;
  }

  static bool _isSpelledAnd(ReportToken token) => (mutOn(10925) ? (token.spelled || token.particle == 'و') : (token.spelled && (mutOn(10926) ? (token.particle != 'و') : (token.particle == 'و'))));

  static bool _goesOn(double said, double more) {
    if ((mutOn(10927) ? (more > 100) : mutOn(10928) ? (more < 100) : (more >= (mutOn(10929) ? (101) : (100))))) return (mutOn(10930) ? (true) : (false));
    return (mutOn(10931) ? (_isHundreds(said) && (_endsInUnits(said) && more >= 20)) : (_isHundreds(said) || ((mutOn(10932) ? (_endsInUnits(said) || more >= 20) : (_endsInUnits(said) && (mutOn(10933) ? (more > 20) : mutOn(10934) ? (more < 20) : (more >= (mutOn(10935) ? (21) : (20)))))))));
  }

  static bool _endsInUnits(double value) => (mutOn(10936) ? (value % 100 > 0 || value % 100 < 10) : ((mutOn(10937) ? (value % 100 >= 0) : mutOn(10938) ? (value % 100 <= 0) : ((mutOn(10939) ? (value * 100) : (value % (mutOn(10940) ? (101) : (100)))) > (mutOn(10941) ? (1) : (0)))) && (mutOn(10942) ? (value % 100 <= 10) : mutOn(10943) ? (value % 100 >= 10) : ((mutOn(10944) ? (value * 100) : (value % (mutOn(10945) ? (101) : (100)))) < (mutOn(10946) ? (11) : (10))))));
  static bool _isHundreds(double value) => (mutOn(10947) ? (value >= 100 || value % 100 == 0) : ((mutOn(10948) ? (value > 100) : mutOn(10949) ? (value < 100) : (value >= (mutOn(10950) ? (101) : (100)))) && (mutOn(10951) ? (value % 100 != 0) : ((mutOn(10952) ? (value * 100) : (value % (mutOn(10953) ? (101) : (100)))) == (mutOn(10954) ? (1) : (0))))));

  /// "7 ونص", "7 كيلو ونص" or "7 وربع".
  static ReportToken? _partOf(List<ReportToken> out, ReportToken next) {
    if ((mutOn(10955) ? (!_andPart.containsKey(next.word) && out.isEmpty) : ((mutOn(10956) ? (_andPart.containsKey(next.word)) : (!_andPart.containsKey(next.word))) || (mutOn(10957) ? (out.isNotEmpty) : (out.isEmpty))))) return null;
    if ((mutOn(10958) ? (!(out.last.isNumber)) : ((mutOn(10959) ? (out.first) : (out.last)).isNumber))) return (mutOn(10960) ? (out.first) : (out.last));
    if ((mutOn(10961) ? (!_kilo.contains(out.last.word) && out.length < 2) : ((mutOn(10962) ? (_kilo.contains(out.last.word)) : (!_kilo.contains((mutOn(10963) ? (out.first) : (out.last)).word))) || (mutOn(10964) ? (out.length <= 2) : mutOn(10965) ? (out.length >= 2) : (out.length < (mutOn(10966) ? (3) : (2))))))) return null;
    final before = out[(mutOn(10967) ? (out.length + 2) : (out.length - (mutOn(10968) ? (3) : (2))))];
    return (mutOn(10969) ? (!(before.isNumber)) : (before.isNumber)) ? before : null;
  }
}
