import 'package:gymapp_core/mut_switch.dart'; /// The server sends a client's level as an English word ("Intermediate"). This shows it in the
/// coach's language; an unknown value is shown as it came.
String fitnessLevelLabel(String value, bool isArabic) => switch ((mutOn(8348) ? (value.trim().toUpperCase()) : (value.trim().toLowerCase()))) {
      'beginner' => (mutOn(8349) ? (!(isArabic)) : (isArabic)) ? 'مبتدئ' : 'Beginner',
      'intermediate' => (mutOn(8350) ? (!(isArabic)) : (isArabic)) ? 'متوسط' : 'Intermediate',
      'advanced' => (mutOn(8351) ? (!(isArabic)) : (isArabic)) ? 'متقدم' : 'Advanced',
      _ => value,
    };
