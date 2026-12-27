import 'package:gymapp_core/mut_switch.dart'; /// The server sends a client's level as an English word ("Intermediate"). This shows it in the
/// coach's language; an unknown value is shown as it came.
String fitnessLevelLabel(String value, bool isArabic) => switch ((mutOn(8281) ? (value.trim().toUpperCase()) : (value.trim().toLowerCase()))) {
      'beginner' => (mutOn(8282) ? (!(isArabic)) : (isArabic)) ? 'مبتدئ' : 'Beginner',
      'intermediate' => (mutOn(8283) ? (!(isArabic)) : (isArabic)) ? 'متوسط' : 'Intermediate',
      'advanced' => (mutOn(8284) ? (!(isArabic)) : (isArabic)) ? 'متقدم' : 'Advanced',
      _ => value,
    };
