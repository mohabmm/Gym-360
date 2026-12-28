import 'package:gymapp_core/gymapp_core.dart';

import '../../../core/friendly_error.dart';

/// The server's reasons a member can do something about. Its own sentences are English.
const _reasonsAr = {
  'User.EmailAlreadyExists': 'الإيميل ده متسجّل قبل كده. سجّل دخولك أو استخدم إيميل تاني.',
  'User.InvalidEmail': 'الإيميل مش مكتوب صح.',
  'User.InvalidPhoneNumber': 'رقم الموبايل مش مكتوب صح.',
  'Gyms.GymCodeNotFound': 'مفيش جيم بالكود ده. راجع الكود مع الاستقبال.',
  'User.TraineeMustUseStaffCreate': 'الاستقبال هو اللي بيضيفك للجيم. اطلب منهم يسجّلوك بنفس الإيميل.',
  'User.AccountSuspended': 'حسابك موقوف. كلّم الاستقبال في الجيم.',
  'User.AccountDeleted': 'الحساب ده اتمسح. كلّم الاستقبال في الجيم.',
  'User.InvalidOtp': 'الكود مش صح. راجع آخر رسالة وصلتك.',
  'User.OtpExpired': 'الكود ده انتهى. اطلب كود جديد.',
  ApiException.samePasswordCode: 'دي نفس كلمة المرور القديمة. اختار واحدة غيرها.',
  ApiException.sharedPasswordCode: 'دي كلمة المرور اللي الكل بيبدأ بيها. اختار واحدة انت بس اللي عارفها.',
  // Asked for a code with an email that has no account.
  'User.InvalidCredentials': 'الكود مش صح. راجع آخر رسالة وصلتك.',
};

const _reasonsEn = {
  'User.EmailAlreadyExists': 'This email already has an account. Sign in or use another email.',
  'User.InvalidEmail': 'The email is not written correctly.',
  'User.InvalidPhoneNumber': 'The phone number is not written correctly.',
  'Gyms.GymCodeNotFound': 'No gym has this code. Check it with reception.',
  'User.TraineeMustUseStaffCreate': 'Reception adds you to the gym. Ask them to register you with this email.',
  'User.AccountSuspended': 'Your account is stopped. Please ask the desk at your gym.',
  'User.AccountDeleted': 'This account was deleted. Please ask the desk at your gym.',
  'User.InvalidOtp': 'The code is not right. Check the last mail you got.',
  'User.OtpExpired': 'This code has expired. Ask for a new one.',
  ApiException.samePasswordCode: 'This is your old password. Choose another one.',
  ApiException.sharedPasswordCode: 'This is the password everybody starts with. Choose one only you know.',
  'User.InvalidCredentials': 'The code is not right. Check the last mail you got.',
};

/// Why signing up or linking a gym failed, in the member's language.
String authErrorText(Object error, {required bool isArabic}) {
  final code = error is ApiException ? error.errorCode : null;
  return (isArabic ? _reasonsAr : _reasonsEn)[code] ?? friendlyError(error, isArabic: isArabic);
}
