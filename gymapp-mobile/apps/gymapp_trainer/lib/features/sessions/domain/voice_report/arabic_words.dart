/// Small text helpers for reading a coach's report: Arabic letters written several ways are
/// folded together, digits become western, and attached particles ("و", "ب", "ال") come off.
abstract final class ArabicWords {
  static final _marks = RegExp('[\u064B-\u0652\u0670\u0640]');
  static final _alef = RegExp('[أإآٱ]');
  static final _arabicDigit = RegExp('[٠-٩]');
  static final _pluralEs = RegExp(r'[a-z]{3,}(ch|sh|ss|x)es$');
  static final _pluralS = RegExp(r'[a-z]{2,}[^s]s$');
  static const _particles = ['', 'ال', 'و', 'وال', 'ب', 'بال', 'وب', 'لل', 'ع', 'عال', 'ف'];

  static String normalize(String text) => text
      .toLowerCase()
      .replaceAll(_marks, '')
      .replaceAll(_alef, 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');

  /// "٣" → "3", one character for one, so positions in the text stay the same.
  static String westernDigits(String text) =>
      text.replaceAllMapped(_arabicDigit, (m) => '${m[0]!.codeUnitAt(0) - 0x0660}');

  /// The words of a phrase already known to be a name (a library exercise).
  static List<String> split(String text) => RegExp(r'[\u0620-\u065F\u066E-\u06FFa-z0-9]+')
      .allMatches(normalize(westernDigits(text)))
      .map((m) => m[0]!)
      .toList();

  /// [word] as it stands and with each particle taken off: "والسكوات" → "والسكوات", "السكوات", "سكوات".
  static List<String> bareForms(String word) {
    final forms = [
      for (final p in _particles)
        if (word.startsWith(p) && word.length - p.length >= 2) word.substring(p.length),
    ];
    final one = singular(word);
    return one == word ? forms : [...forms, one];
  }

  static String withoutThe(String word) => word.startsWith('ال') && word.length > 4 ? word.substring(2) : word;

  /// English plurals only: "crunches" → "crunch", "dips" → "dip", "press" stays.
  static String singular(String word) {
    if (_pluralEs.hasMatch(word)) return word.substring(0, word.length - 2);
    return _pluralS.hasMatch(word) ? word.substring(0, word.length - 1) : word;
  }

  /// How many letters differ (Levenshtein).
  static int distance(String a, String b) {
    var row = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final next = [i];
      for (var j = 1; j <= b.length; j++) {
        final swap = row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1);
        final gap = (row[j] < next[j - 1] ? row[j] : next[j - 1]) + 1;
        next.add(swap < gap ? swap : gap);
      }
      row = next;
    }
    return row.last;
  }
}
