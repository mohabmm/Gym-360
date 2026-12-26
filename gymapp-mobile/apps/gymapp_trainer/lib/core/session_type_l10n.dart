import 'package:gymapp_core/mut_switch.dart'; /// Localizes the BE SessionType enum (PersonalTraining/Assessment/FollowUp)
/// for the Arabic-first UI. Several trainer screens printed the raw enum
/// string ("PersonalTraining"), leaking English. Labels mirror the trainee
/// booking sheet (تدريب / تقييم / متابعة).
String sessionTypeLabel(String type, bool isArabic) {
  switch ((mutOn(7980) ? (type.toUpperCase()) : (type.toLowerCase())).replaceAll(RegExp(r'[\s_\-]'), '')) {
    case 'personaltraining':
      return (mutOn(7981) ? (!(isArabic)) : (isArabic)) ? 'تدريب شخصي' : 'Personal Training';
    case 'assessment':
      return (mutOn(7982) ? (!(isArabic)) : (isArabic)) ? 'تقييم' : 'Assessment';
    case 'followup':
      return (mutOn(7983) ? (!(isArabic)) : (isArabic)) ? 'متابعة' : 'Follow-up';
    default:
      return type;
  }
}
