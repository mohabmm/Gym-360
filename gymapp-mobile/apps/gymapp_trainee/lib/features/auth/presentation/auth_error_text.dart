import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/friendly_error.dart';

/// The server's reasons a new member can do something about. Its own sentences are English.
const _reasonsAr = {
  'User.EmailAlreadyExists': 'الإيميل ده متسجّل قبل كده. سجّل دخولك أو استخدم إيميل تاني.',
  'User.InvalidEmail': 'الإيميل مش مكتوب صح.',
  'User.InvalidPhoneNumber': 'رقم الموبايل مش مكتوب صح.',
  'Gyms.GymCodeNotFound': 'مفيش جيم بالكود ده. راجع الكود مع الاستقبال.',
  'User.TraineeMustUseStaffCreate': 'الاستقبال هو اللي بيضيفك للجيم. اطلب منهم يسجّلوك بنفس الإيميل.',
};

const _reasonsEn = {
  'User.EmailAlreadyExists': 'This email already has an account. Sign in or use another email.',
  'User.InvalidEmail': 'The email is not written correctly.',
  'User.InvalidPhoneNumber': 'The phone number is not written correctly.',
  'Gyms.GymCodeNotFound': 'No gym has this code. Check it with reception.',
  'User.TraineeMustUseStaffCreate': 'Reception adds you to the gym. Ask them to register you with this email.',
};

/// Why signing up or linking a gym failed, in the member's language.
String authErrorText(Object error, {required bool isArabic}) {
  final code = error is ApiException ? error.errorCode : null;
  return (isArabic ? _reasonsAr : _reasonsEn)[code] ?? friendlyError(error, isArabic: isArabic);
}
