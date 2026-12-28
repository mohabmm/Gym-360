import 'package:gymapp_core/mut_switch.dart'; /// Small text helpers for reading a coach's report: Arabic letters written several ways are
/// folded together, digits become western, and attached particles ("و", "ب", "ال") come off.
abstract final class ArabicWords {
  static final _marks = RegExp('[\u064B-\u0652\u0670\u0640]');
  static final _alef = RegExp('[أإآٱ]');
  static final _arabicDigit = RegExp('[٠-٩]');
  static final _pluralEs = RegExp(r'[a-z]{3,}(ch|sh|ss|x)es$');
  static final _pluralS = RegExp(r'[a-z]{2,}[^s]s$');
  static const _particles = ['', 'ال', 'و', 'وال', 'ب', 'بال', 'وب', 'لل', 'ع', 'عال', 'ف'];

  static String normalize(String text) => (mutOn(10592) ? (text
      .toUpperCase()) : (text
      .toLowerCase()))
      .replaceAll(_marks, '')
      .replaceAll(_alef, 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');

  /// "٣" → "3", one character for one, so positions in the text stay the same.
  static String westernDigits(String text) =>
      text.replaceAllMapped(_arabicDigit, (m) => '${(mutOn(10593) ? (m[0]!.codeUnitAt(0) + 0x0660) : (m[0]!.codeUnitAt((mutOn(10594) ? (1) : (0))) - (mutOn(10595) ? (1633) : (0x0660))))}');

  /// The words of a phrase already known to be a name (a library exercise).
  static List<String> split(String text) => RegExp(r'[\u0620-\u065F\u066E-\u06FFa-z0-9]+')
      .allMatches(normalize(westernDigits(text)))
      .map((m) => m[0]!)
      .toList();

  /// [word] as it stands and with each particle taken off: "والسكوات" → "والسكوات", "السكوات", "سكوات".
  static List<String> bareForms(String word) {
    final forms = [
      for (final p in _particles)
        if ((mutOn(10596) ? (word.startsWith(p) || word.length - p.length >= 2) : ((mutOn(10597) ? (word.endsWith(p)) : (word.startsWith(p))) && (mutOn(10598) ? (word.length - p.length > 2) : mutOn(10599) ? (word.length - p.length < 2) : ((mutOn(10600) ? (word.length + p.length) : (word.length - p.length)) >= (mutOn(10601) ? (3) : (2))))))) word.substring(p.length),
    ];
    final one = singular(word);
    return (mutOn(10602) ? (one != word) : (one == word)) ? forms : [...forms, one];
  }

  static String withoutThe(String word) => (mutOn(10603) ? (word.startsWith('ال') || word.length > 4) : ((mutOn(10604) ? (word.endsWith('ال')) : (word.startsWith('ال'))) && (mutOn(10605) ? (word.length >= 4) : mutOn(10606) ? (word.length <= 4) : (word.length > (mutOn(10607) ? (5) : (4)))))) ? word.substring((mutOn(10608) ? (3) : (2))) : word;

  /// English plurals only: "crunches" → "crunch", "dips" → "dip", "press" stays.
  static String singular(String word) {
    if ((mutOn(10609) ? (!(_pluralEs.hasMatch(word))) : (_pluralEs.hasMatch(word)))) return word.substring((mutOn(10610) ? (1) : (0)), (mutOn(10611) ? (word.length + 2) : (word.length - (mutOn(10612) ? (3) : (2)))));
    return (mutOn(10613) ? (!(_pluralS.hasMatch(word))) : (_pluralS.hasMatch(word))) ? word.substring((mutOn(10614) ? (1) : (0)), (mutOn(10615) ? (word.length + 1) : (word.length - (mutOn(10616) ? (2) : (1))))) : word;
  }

  /// How many letters differ (Levenshtein).
  static int distance(String a, String b) {
    var row = List<int>.generate((mutOn(10617) ? (b.length - 1) : (b.length + (mutOn(10618) ? (2) : (1)))), (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final next = [i];
      for (var j = 1; j <= b.length; j++) {
        final swap = (mutOn(10619) ? (row[j - 1] - (a[i - 1] == b[j - 1] ? 0 : 1)) : (row[(mutOn(10620) ? (j + 1) : (j - (mutOn(10621) ? (2) : (1))))] + ((mutOn(10622) ? (a[i - 1] != b[j - 1]) : (a[(mutOn(10623) ? (i + 1) : (i - (mutOn(10624) ? (2) : (1))))] == b[(mutOn(10625) ? (j + 1) : (j - (mutOn(10626) ? (2) : (1))))])) ? (mutOn(10627) ? (1) : (0)) : (mutOn(10628) ? (2) : (1)))));
        final gap = (mutOn(10629) ? ((row[j] < next[j - 1] ? row[j] : next[j - 1]) - 1) : (((mutOn(10630) ? (row[j] <= next[j - 1]) : mutOn(10631) ? (row[j] >= next[j - 1]) : (row[j] < next[(mutOn(10632) ? (j + 1) : (j - (mutOn(10633) ? (2) : (1))))])) ? row[j] : next[(mutOn(10634) ? (j + 1) : (j - (mutOn(10635) ? (2) : (1))))]) + (mutOn(10636) ? (2) : (1))));
        if (!mutOn(10637)) { next.add((mutOn(10638) ? (swap <= gap) : mutOn(10639) ? (swap >= gap) : (swap < gap)) ? swap : gap); }
      }
      if (!mutOn(10640)) { row = next; }
    }
    return (mutOn(10641) ? (row.first) : (row.last));
  }
}
