/// Arabic wording for a number of sessions, following the Arabic plural rules:
/// one «حصة واحدة», two «حصتين», 3–10 «حصص», 11 and up «حصة».
String sessionsAr(int n) {
  if (n == 1) return 'حصة واحدة';
  if (n == 2) return 'حصتين';
  return n >= 3 && n <= 10 ? '$n حصص' : '$n حصة';
}

/// An Arabic noun in the four forms a count needs: one, two, 3–10 and 11 and up.
class ArabicNoun {
  final String one;
  final String two;
  final String few;
  final String many;

  const ArabicNoun({required this.one, required this.two, required this.few, required this.many});

  static const weeks = ArabicNoun(one: 'أسبوع واحد', two: 'أسبوعين', few: 'أسابيع', many: 'أسبوع');
  static const days = ArabicNoun(one: 'يوم واحد', two: 'يومين', few: 'أيام', many: 'يوم');
  static const sets = ArabicNoun(one: 'مجموعة واحدة', two: 'مجموعتين', few: 'مجموعات', many: 'مجموعة');
  static const exercises = ArabicNoun(one: 'تمرين واحد', two: 'تمرينين', few: 'تمارين', many: 'تمرين');

  /// "أسبوع واحد", "أسبوعين", "4 أسابيع", "12 أسبوع".
  String of(int n) => switch (n) { 1 => one, 2 => two, _ => '$n ${n >= 3 && n <= 10 ? few : many}' };
}
