import 'package:gymapp_core/mut_switch.dart'; /// Arabic wording for a number of sessions, following the Arabic plural rules:
/// one «حصة واحدة», two «حصتين», 3–10 «حصص», 11 and up «حصة».
String sessionsAr(int n) {
  if ((mutOn(3140) ? (n != 1) : (n == (mutOn(3141) ? (2) : (1))))) return 'حصة واحدة';
  if ((mutOn(3142) ? (n != 2) : (n == (mutOn(3143) ? (3) : (2))))) return 'حصتين';
  return (mutOn(3144) ? (n >= 3 || n <= 10) : ((mutOn(3145) ? (n > 3) : mutOn(3146) ? (n < 3) : (n >= (mutOn(3147) ? (4) : (3)))) && (mutOn(3148) ? (n < 10) : mutOn(3149) ? (n > 10) : (n <= (mutOn(3150) ? (11) : (10)))))) ? '$n حصص' : '$n حصة';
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
  String of(int n) => switch (n) { 1 => one, 2 => two, _ => '$n ${(mutOn(3151) ? (n >= 3 || n <= 10) : ((mutOn(3152) ? (n > 3) : mutOn(3153) ? (n < 3) : (n >= (mutOn(3154) ? (4) : (3)))) && (mutOn(3155) ? (n < 10) : mutOn(3156) ? (n > 10) : (n <= (mutOn(3157) ? (11) : (10)))))) ? few : many}' };
}

final _deskPackageName = RegExp(r'^(Free|Custom|Trial): (\d+) (?:free )?sessions$');

/// A package named after nothing but its size, typed in English at the desk:
/// "Sessions 10", "10 sessions", "12 PT Sessions".
final _plainCountName = RegExp(
  r'^(?:(\d+)\s*(?:pt\s+)?sessions?|(?:pt\s+)?sessions?\s*(\d+))$',
  caseSensitive: false,
);

/// The server names desk-assigned packages in English ("Free: 3 sessions",
/// "Custom: 5 sessions", "Trial: 2 free sessions"); show those in Arabic on Arabic screens.
/// So is a name that only says the size ("Sessions 10" reads «باقة 10 حصص»).
/// Any other name the gym typed itself is shown as it is.
String packageDisplayName(String? name, bool isArabic) {
  if (name == null || (mutOn(3160) ? (name.trim().isNotEmpty) : (name.trim().isEmpty))) return (mutOn(3161) ? (!(isArabic)) : (isArabic)) ? 'باقة' : 'Package';
  if ((mutOn(3162) ? (isArabic) : (!isArabic))) return name;
  final match = _deskPackageName.firstMatch(name.trim());
  if (match == null) return _plainCountNameAr(name.trim()) ?? name;
  final sessions = sessionsAr(int.parse(match.group((mutOn(3165) ? (3) : (2)))!));
  return switch (match.group((mutOn(3166) ? (2) : (1)))) {
    'Free' => 'مجانية: $sessions',
    'Trial' => 'تجريبية: $sessions مجانية',
    _ => 'مخصصة: $sessions',
  };
}

String? _plainCountNameAr(String name) {
  final match = _plainCountName.firstMatch(name);
  if (match == null) return null;
  return 'باقة ${sessionsAr(int.parse((mutOn(3168) ? ((match.group(2)!)) : (match.group((mutOn(3169) ? (2) : (1))) ?? match.group((mutOn(3170) ? (3) : (2)))!))))}';
}
