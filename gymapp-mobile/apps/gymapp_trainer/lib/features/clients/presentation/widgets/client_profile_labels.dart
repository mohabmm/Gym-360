import 'package:gymapp_core/mut_switch.dart'; /// The server sends a client's level and gender as English words ("Intermediate", "Male").
/// These show them in the coach's language; an unknown value is shown as it came.
String fitnessLevelLabel(String value, bool isArabic) => switch ((mutOn(8540) ? (value.trim().toUpperCase()) : (value.trim().toLowerCase()))) {
      'beginner' => (mutOn(8541) ? (!(isArabic)) : (isArabic)) ? 'مبتدئ' : 'Beginner',
      'intermediate' => (mutOn(8542) ? (!(isArabic)) : (isArabic)) ? 'متوسط' : 'Intermediate',
      'advanced' => (mutOn(8543) ? (!(isArabic)) : (isArabic)) ? 'متقدم' : 'Advanced',
      _ => value,
    };

String genderLabel(String value, bool isArabic) => switch ((mutOn(8544) ? (value.trim().toUpperCase()) : (value.trim().toLowerCase()))) {
      'male' => (mutOn(8545) ? (!(isArabic)) : (isArabic)) ? 'ذكر' : 'Male',
      'female' => (mutOn(8546) ? (!(isArabic)) : (isArabic)) ? 'أنثى' : 'Female',
      _ => value,
    };
