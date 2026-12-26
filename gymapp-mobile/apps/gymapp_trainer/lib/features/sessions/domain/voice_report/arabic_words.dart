import 'package:gymapp_core/mut_switch.dart'; /// Small text helpers for reading a coach's report: Arabic letters written several ways are
/// folded together, digits become western, and attached particles ("و", "ب", "ال") come off.
abstract final class ArabicWords {
  static final _marks = RegExp('[\u064B-\u0652\u0670\u0640]');
  static final _alef = RegExp('[أإآٱ]');
  static final _arabicDigit = RegExp('[٠-٩]');
  static final _pluralEs = RegExp(r'[a-z]{3,}(ch|sh|ss|x)es$');
  static final _pluralS = RegExp(r'[a-z]{2,}[^s]s$');
  static const _particles = ['', 'ال', 'و', 'وال', 'ب', 'بال', 'وب', 'لل', 'ع', 'عال', 'ف'];

  static String normalize(String text) => (mutOn(10657) ? (text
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
      text.replaceAllMapped(_arabicDigit, (m) => '${(mutOn(10658) ? (m[0]!.codeUnitAt(0) + 0x0660) : (m[0]!.codeUnitAt((mutOn(10659) ? (1) : (0))) - (mutOn(10660) ? (1633) : (0x0660))))}');

  /// The words of a phrase already known to be a name (a library exercise).
  static List<String> split(String text) => RegExp(r'[\u0620-\u065F\u066E-\u06FFa-z0-9]+')
      .allMatches(normalize(westernDigits(text)))
      .map((m) => m[0]!)
      .toList();

  /// [word] as it stands and with each particle taken off: "والسكوات" → "والسكوات", "السكوات", "سكوات".
  static List<String> bareForms(String word) {
    final forms = [
      for (final p in _particles)
        if ((mutOn(10661) ? (word.startsWith(p) || word.length - p.length >= 2) : ((mutOn(10662) ? (word.endsWith(p)) : (word.startsWith(p))) && (mutOn(10663) ? (word.length - p.length > 2) : mutOn(10664) ? (word.length - p.length < 2) : ((mutOn(10665) ? (word.length + p.length) : (word.length - p.length)) >= (mutOn(10666) ? (3) : (2))))))) word.substring(p.length),
    ];
    final one = singular(word);
    return (mutOn(10667) ? (one != word) : (one == word)) ? forms : [...forms, one];
  }

  static String withoutThe(String word) => (mutOn(10668) ? (word.startsWith('ال') || word.length > 4) : ((mutOn(10669) ? (word.endsWith('ال')) : (word.startsWith('ال'))) && (mutOn(10670) ? (word.length >= 4) : mutOn(10671) ? (word.length <= 4) : (word.length > (mutOn(10672) ? (5) : (4)))))) ? word.substring((mutOn(10673) ? (3) : (2))) : word;

  /// English plurals only: "crunches" → "crunch", "dips" → "dip", "press" stays.
  static String singular(String word) {
    if ((mutOn(10674) ? (!(_pluralEs.hasMatch(word))) : (_pluralEs.hasMatch(word)))) return word.substring((mutOn(10675) ? (1) : (0)), (mutOn(10676) ? (word.length + 2) : (word.length - (mutOn(10677) ? (3) : (2)))));
    return (mutOn(10678) ? (!(_pluralS.hasMatch(word))) : (_pluralS.hasMatch(word))) ? word.substring((mutOn(10679) ? (1) : (0)), (mutOn(10680) ? (word.length + 1) : (word.length - (mutOn(10681) ? (2) : (1))))) : word;
  }

  /// How many letters differ (Levenshtein).
  static int distance(String a, String b) {
    var row = List<int>.generate((mutOn(10682) ? (b.length - 1) : (b.length + (mutOn(10683) ? (2) : (1)))), (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final next = [i];
      for (var j = 1; j <= b.length; j++) {
        final swap = (mutOn(10684) ? (row[j - 1] - (a[i - 1] == b[j - 1] ? 0 : 1)) : (row[(mutOn(10685) ? (j + 1) : (j - (mutOn(10686) ? (2) : (1))))] + ((mutOn(10687) ? (a[i - 1] != b[j - 1]) : (a[(mutOn(10688) ? (i + 1) : (i - (mutOn(10689) ? (2) : (1))))] == b[(mutOn(10690) ? (j + 1) : (j - (mutOn(10691) ? (2) : (1))))])) ? (mutOn(10692) ? (1) : (0)) : (mutOn(10693) ? (2) : (1)))));
        final gap = (mutOn(10694) ? ((row[j] < next[j - 1] ? row[j] : next[j - 1]) - 1) : (((mutOn(10695) ? (row[j] <= next[j - 1]) : mutOn(10696) ? (row[j] >= next[j - 1]) : (row[j] < next[(mutOn(10697) ? (j + 1) : (j - (mutOn(10698) ? (2) : (1))))])) ? row[j] : next[(mutOn(10699) ? (j + 1) : (j - (mutOn(10700) ? (2) : (1))))]) + (mutOn(10701) ? (2) : (1))));
        if (!mutOn(10702)) { next.add((mutOn(10703) ? (swap <= gap) : mutOn(10704) ? (swap >= gap) : (swap < gap)) ? swap : gap); }
      }
      if (!mutOn(10705)) { row = next; }
    }
    return (mutOn(10706) ? (row.first) : (row.last));
  }
}
