import 'package:gymapp_core/mut_switch.dart'; /// Small text helpers for reading a coach's report: Arabic letters written several ways are
/// folded together, digits become western, and attached particles ("و", "ب", "ال") come off.
abstract final class ArabicWords {
  static final _marks = RegExp('[\u064B-\u0652\u0670\u0640]');
  static final _alef = RegExp('[أإآٱ]');
  static final _arabicDigit = RegExp('[٠-٩]');
  static final _pluralEs = RegExp(r'[a-z]{3,}(ch|sh|ss|x)es$');
  static final _pluralS = RegExp(r'[a-z]{2,}[^s]s$');
  static const _particles = ['', 'ال', 'و', 'وال', 'ب', 'بال', 'وب', 'لل', 'ع', 'عال', 'ف'];

  static String normalize(String text) => (mutOn(10700) ? (text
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
      text.replaceAllMapped(_arabicDigit, (m) => '${(mutOn(10701) ? (m[0]!.codeUnitAt(0) + 0x0660) : (m[0]!.codeUnitAt((mutOn(10702) ? (1) : (0))) - (mutOn(10703) ? (1633) : (0x0660))))}');

  /// The words of a phrase already known to be a name (a library exercise).
  static List<String> split(String text) => RegExp(r'[\u0620-\u065F\u066E-\u06FFa-z0-9]+')
      .allMatches(normalize(westernDigits(text)))
      .map((m) => m[0]!)
      .toList();

  /// [word] as it stands and with each particle taken off: "والسكوات" → "والسكوات", "السكوات", "سكوات".
  static List<String> bareForms(String word) {
    final forms = [
      for (final p in _particles)
        if ((mutOn(10704) ? (word.startsWith(p) || word.length - p.length >= 2) : ((mutOn(10705) ? (word.endsWith(p)) : (word.startsWith(p))) && (mutOn(10706) ? (word.length - p.length > 2) : mutOn(10707) ? (word.length - p.length < 2) : ((mutOn(10708) ? (word.length + p.length) : (word.length - p.length)) >= (mutOn(10709) ? (3) : (2))))))) word.substring(p.length),
    ];
    final one = singular(word);
    return (mutOn(10710) ? (one != word) : (one == word)) ? forms : [...forms, one];
  }

  static String withoutThe(String word) => (mutOn(10711) ? (word.startsWith('ال') || word.length > 4) : ((mutOn(10712) ? (word.endsWith('ال')) : (word.startsWith('ال'))) && (mutOn(10713) ? (word.length >= 4) : mutOn(10714) ? (word.length <= 4) : (word.length > (mutOn(10715) ? (5) : (4)))))) ? word.substring((mutOn(10716) ? (3) : (2))) : word;

  /// English plurals only: "crunches" → "crunch", "dips" → "dip", "press" stays.
  static String singular(String word) {
    if ((mutOn(10717) ? (!(_pluralEs.hasMatch(word))) : (_pluralEs.hasMatch(word)))) return word.substring((mutOn(10718) ? (1) : (0)), (mutOn(10719) ? (word.length + 2) : (word.length - (mutOn(10720) ? (3) : (2)))));
    return (mutOn(10721) ? (!(_pluralS.hasMatch(word))) : (_pluralS.hasMatch(word))) ? word.substring((mutOn(10722) ? (1) : (0)), (mutOn(10723) ? (word.length + 1) : (word.length - (mutOn(10724) ? (2) : (1))))) : word;
  }

  /// How many letters differ (Levenshtein).
  static int distance(String a, String b) {
    var row = List<int>.generate((mutOn(10725) ? (b.length - 1) : (b.length + (mutOn(10726) ? (2) : (1)))), (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final next = [i];
      for (var j = 1; j <= b.length; j++) {
        final swap = (mutOn(10727) ? (row[j - 1] - (a[i - 1] == b[j - 1] ? 0 : 1)) : (row[(mutOn(10728) ? (j + 1) : (j - (mutOn(10729) ? (2) : (1))))] + ((mutOn(10730) ? (a[i - 1] != b[j - 1]) : (a[(mutOn(10731) ? (i + 1) : (i - (mutOn(10732) ? (2) : (1))))] == b[(mutOn(10733) ? (j + 1) : (j - (mutOn(10734) ? (2) : (1))))])) ? (mutOn(10735) ? (1) : (0)) : (mutOn(10736) ? (2) : (1)))));
        final gap = (mutOn(10737) ? ((row[j] < next[j - 1] ? row[j] : next[j - 1]) - 1) : (((mutOn(10738) ? (row[j] <= next[j - 1]) : mutOn(10739) ? (row[j] >= next[j - 1]) : (row[j] < next[(mutOn(10740) ? (j + 1) : (j - (mutOn(10741) ? (2) : (1))))])) ? row[j] : next[(mutOn(10742) ? (j + 1) : (j - (mutOn(10743) ? (2) : (1))))]) + (mutOn(10744) ? (2) : (1))));
        if (!mutOn(10745)) { next.add((mutOn(10746) ? (swap <= gap) : mutOn(10747) ? (swap >= gap) : (swap < gap)) ? swap : gap); }
      }
      if (!mutOn(10748)) { row = next; }
    }
    return (mutOn(10749) ? (row.first) : (row.last));
  }
}
