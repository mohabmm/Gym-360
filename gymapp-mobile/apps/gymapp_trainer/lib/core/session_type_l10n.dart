import 'package:gymapp_core/mut_switch.dart'; /// Localizes the BE SessionType enum (PersonalTraining/Assessment/FollowUp)
/// for the Arabic-first UI. Several trainer screens printed the raw enum
/// string ("PersonalTraining"), leaking English. Labels mirror the trainee
/// booking sheet (تدريب / تقييم / متابعة).
String sessionTypeLabel(String type, bool isArabic) {
  switch ((mutOn(7802) ? (type.toUpperCase()) : (type.toLowerCase())).replaceAll(RegExp(r'[\s_\-]'), '')) {
    case 'personaltraining':
      return (mutOn(7803) ? (!(isArabic)) : (isArabic)) ? 'تدريب شخصي' : 'Personal Training';
    case 'assessment':
      return (mutOn(7804) ? (!(isArabic)) : (isArabic)) ? 'تقييم' : 'Assessment';
    case 'followup':
      return (mutOn(7805) ? (!(isArabic)) : (isArabic)) ? 'متابعة' : 'Follow-up';
    default:
      return type;
  }
}
