import 'package:gymapp_core/mut_switch.dart'; /// Arabic wording for a number of sessions, following the Arabic plural rules:
/// one «حصة واحدة», two «حصتين», 3–10 «حصص», 11 and up «حصة».
String sessionsAr(int n) {
  if ((mutOn(3074) ? (n != 1) : (n == (mutOn(3075) ? (2) : (1))))) return 'حصة واحدة';
  if ((mutOn(3076) ? (n != 2) : (n == (mutOn(3077) ? (3) : (2))))) return 'حصتين';
  return (mutOn(3078) ? (n >= 3 || n <= 10) : ((mutOn(3079) ? (n > 3) : mutOn(3080) ? (n < 3) : (n >= (mutOn(3081) ? (4) : (3)))) && (mutOn(3082) ? (n < 10) : mutOn(3083) ? (n > 10) : (n <= (mutOn(3084) ? (11) : (10)))))) ? '$n حصص' : '$n حصة';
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
  static const packages = ArabicNoun(one: 'باقة واحدة', two: 'باقتين', few: 'باقات', many: 'باقة');
  static const checkIns = ArabicNoun(one: 'قياس واحد', two: 'قياسين', few: 'قياسات', many: 'قياس');
  static const cars = ArabicNoun(one: 'عربية واحدة', two: 'عربيتين', few: 'عربيات', many: 'عربية');
  static const records = ArabicNoun(one: 'رقم قياسي', two: 'رقمين قياسيين', few: 'أرقام قياسية', many: 'رقم قياسي');
  static const newRecords =
      ArabicNoun(one: 'رقم قياسي جديد', two: 'رقمين قياسيين جديدين', few: 'أرقام قياسية جديدة', many: 'رقم قياسي جديد');
  static const improved = ArabicNoun(one: 'تمرين واحد تحسن', two: 'تمرينين تحسنوا', few: 'تمارين تحسنت', many: 'تمرين تحسن');
  static const targets = ArabicNoun(one: 'هدف واحد', two: 'هدفين', few: 'أهداف', many: 'هدف');
  static const reps = ArabicNoun(one: 'عدة واحدة', two: 'عدتين', few: 'عدات', many: 'عدة');

  /// "أسبوع واحد", "أسبوعين", "4 أسابيع", "12 أسبوع".
  String of(int n) => switch (n) { 1 => one, 2 => two, _ => '$n ${beside(n)}' };

  /// The word alone, for a number already printed next to it: "4 من 12 تمرين".
  String beside(int n) => (mutOn(3085) ? (n >= 3 || n <= 10) : ((mutOn(3086) ? (n > 3) : mutOn(3087) ? (n < 3) : (n >= (mutOn(3088) ? (4) : (3)))) && (mutOn(3089) ? (n < 10) : mutOn(3090) ? (n > 10) : (n <= (mutOn(3091) ? (11) : (10)))))) ? few : many;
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
  if (name == null || (mutOn(3094) ? (name.trim().isNotEmpty) : (name.trim().isEmpty))) return (mutOn(3095) ? (!(isArabic)) : (isArabic)) ? 'باقة' : 'Package';
  if ((mutOn(3096) ? (isArabic) : (!isArabic))) return name;
  final match = _deskPackageName.firstMatch(name.trim());
  if (match == null) return _plainCountNameAr(name.trim()) ?? name;
  final sessions = sessionsAr(int.parse(match.group((mutOn(3099) ? (3) : (2)))!));
  return switch (match.group((mutOn(3100) ? (2) : (1)))) {
    'Free' => 'مجانية: $sessions',
    'Trial' => 'تجريبية: $sessions مجانية',
    _ => 'مخصصة: $sessions',
  };
}

String? _plainCountNameAr(String name) {
  final match = _plainCountName.firstMatch(name);
  if (match == null) return null;
  return 'باقة ${sessionsAr(int.parse((mutOn(3102) ? ((match.group(2)!)) : (match.group((mutOn(3103) ? (2) : (1))) ?? match.group((mutOn(3104) ? (3) : (2)))!))))}';
}
