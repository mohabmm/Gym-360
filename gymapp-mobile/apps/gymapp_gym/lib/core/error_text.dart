import 'package:gymapp_core/gymapp_core.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Turns anything thrown by a staff-app action into text that is safe to show in a
/// snackbar, in the screen's language.
///
/// The API answers in English whatever `Accept-Language` says, and a crash inside the app
/// reads like `type 'Null' is not a subtype…`. Neither belongs on the desk's screen, so the
/// text is picked in this order: connection trouble, the server's error code, a known
/// server sentence (older servers send no code), then a plain line for the status. Only an
/// English screen may show a sentence the server wrote for a refused request as it is.
///
/// [isArabic] defaults to the app's saved locale, for call sites that have no
/// BuildContext left after an await.
String staffErrorText(Object error, {bool? isArabic}) {
  final arabic = isArabic ?? _savedLocaleIsArabic();
  if (error is! ApiException) return _ownErrorText(error, arabic);
  return ConnectionErrorText.of(error, isArabic: arabic) ??
      SignInRefusal.of(error, isArabic: arabic) ??
      _known(error)?.pick(arabic) ??
      _serverSentence(error, arabic) ??
      (_byStatus[_statusGroup(error.statusCode)] ?? _generic).pick(arabic);
}

/// One message in both languages.
typedef _Wording = ({String ar, String en});

extension on _Wording {
  String pick(bool arabic) => arabic ? ar : en;
}

_Wording? _known(ApiException error) => _byCode[error.errorCode] ?? _byMessage[error.message.trim()];

/// What the server wrote for a refused request (4xx), for English screens only. Anything
/// else (no status, a server crash, the placeholder sentence) is not written for people.
String? _serverSentence(ApiException error, bool arabic) {
  final message = error.message.trim();
  final status = error.statusCode ?? 0;
  final refused = status >= 400 && status < 500;
  final written = message.isNotEmpty && message != 'Something went wrong.';
  return !arabic && refused && written ? message : null;
}

/// An error the app raised itself. `Exception('…')` carries a message written for the
/// desk; any other error (a type error, a state error) is a crash and gets the plain line.
String _ownErrorText(Object error, bool arabic) {
  const prefix = 'Exception: ';
  final text = error.toString();
  if (!text.startsWith(prefix)) return _generic.pick(arabic);
  final message = text.substring(prefix.length);
  return _byMessage[message]?.pick(arabic) ?? message;
}

/// 5xx answers share one line; other statuses are looked up as they are.
int _statusGroup(int? status) => status != null && status >= 500 ? 500 : status ?? 0;

bool _savedLocaleIsArabic() {
  try {
    if (Hive.isBoxOpen(StorageKeys.settingsBox)) {
      final saved = Hive.box(StorageKeys.settingsBox)
          .get(StorageKeys.locale, defaultValue: AppConstants.localeAr);
      return saved == AppConstants.localeAr;
    }
  } catch (_) {
    // Fall through to the Arabic-first default.
  }
  return true;
}

const _Wording _generic = (ar: 'حدث خطأ. يرجى المحاولة مرة أخرى.', en: 'Something went wrong. Please try again.');

const _Wording _sessionEnded = (ar: 'انتهت الجلسة. يرجى تسجيل الدخول مرة أخرى.', en: 'Your session ended. Please sign in again.');

const _Wording _badDetails = (ar: 'البيانات مش مظبوطة. راجعها وجرّب تاني.', en: 'Some details are not right. Check them and try again.');

const _Wording _noGym = (ar: 'الحساب ده مش مربوط بجيم. سجّل الدخول تاني.', en: 'This account is not linked to a gym. Please sign in again.');

const _Wording _alreadyInGym = (ar: 'العضو مضاف بالفعل إلى هذا الجيم.', en: 'The member is already added to this gym.');

const _Wording _hasCoach = (
  ar: 'العضو ده لسه معاه حصص مع مدرب. تقدر تعيّن مدرب تاني بعد ما الحصص دي تخلص.',
  en: 'This member still has sessions with a coach. Another coach can be assigned once those sessions are used.',
);

const _Wording _wrongLogin = (ar: 'البريد الإلكتروني أو كلمة المرور غير صحيحة.', en: 'The email or password is not correct.');

const _Wording _unknownMember = (ar: 'العضو غير موجود. اتأكد من الرقم أو اسأل الموظف.', en: 'Member not found. Check the number or ask the front desk.');

const _Wording _checkedInToday = (ar: 'تم تسجيل حضور هذا العضو اليوم بالفعل.', en: 'This member is already checked in today.');

const _Wording _featureOff = (ar: 'الخاصية دي مش مفعّلة للجيم.', en: 'This feature is not switched on for this gym.');

const _Wording _frozen = (ar: 'عضوية هذا العضو مجمدة ولا يمكن تسجيل حضوره.', en: "This member's membership is frozen, so they cannot check in.");

/// A second decision on a session the desk already reviewed. The server's own sentence
/// reads "check your data" in Arabic and blames the desk; nothing is wrong with its data.
const _Wording _sessionReviewed = (ar: 'الحصة دي اتراجعت خلاص.', en: 'This session was already reviewed.');

/// Whether [error] is the server refusing a second decision on a reviewed session, by its
/// code or, from an older server, its sentence: both are looked up the way the text is.
bool sessionAlreadyReviewed(Object error) => error is ApiException && _known(error) == _sessionReviewed;

const Map<int, _Wording> _byStatus = {
  400: _badDetails,
  401: _sessionEnded,
  403: (ar: 'ليس لديك صلاحية لتنفيذ هذا الإجراء.', en: "You don't have permission to do this."),
  404: (ar: 'العنصر المطلوب غير موجود.', en: 'This item was not found.'),
  408: (ar: 'الخادم لا يستجيب. يرجى المحاولة مرة أخرى.', en: 'The server is not answering. Please try again.'),
  409: (ar: 'العملية دي اتعملت قبل كده، أو بتتعارض مع حاجة موجودة.', en: 'This was already done, or it conflicts with something that exists.'),
  422: _badDetails,
  429: (ar: 'طلبات كتير ورا بعض. استنى شوية وجرّب تاني.', en: 'Too many requests. Wait a moment and try again.'),
  500: (ar: 'حصلت مشكلة في السيرفر. جرّب تاني بعد شوية.', en: 'The server had a problem. Please try again shortly.'),
};

/// The server's error codes (src/Modules/*/Domain/*Errors.cs) the desk meets day to day,
/// and the codes the app raises itself.
const Map<String, _Wording> _byCode = {
  'Billing.PaidMoreThanOwed': (
    ar: 'المبلغ أكبر من الباقي على الباقة.',
    en: 'This is more than what is still owed for the package.',
  ),
  'Billing.PackageMoney.Conflict': (
    ar: 'اتسجلت فلوس على الباقة دي من شوية. راجع المكتوب تحت قبل ما تسجّل تاني.',
    en: 'Money was written down for this package a moment ago. Look at it below before you add more.',
  ),
  'Billing.PackageSessions.Conflict': (
    ar: 'عدد الحصص الباقية اتغيّر من شوية. راجع الأرقام فوق، وبعدين دوس تاني.',
    en: 'The number of sessions left changed a moment ago. Look at the numbers above, then press again.',
  ),
  'Billing.PackageCancelled.Conflict': (
    ar: 'الباقي من الباقة دي اتلغى خلاص. هتلاقي مين وليه مكتوبين على الباقة.',
    en: 'The rest of this package was already cancelled. The package says who did it and why.',
  ),
  'Billing.SessionUnderReview.Conflict': (
    ar: 'فيه حصة من الباقة دي عليها اعتراض مستني رد. رد عليه الأول، وبعدين الغي الباقي.',
    en: "A session of this package has the member's objection waiting for an answer. Answer it first, then cancel the rest.",
  ),
  'Billing.NothingLeftToCancel': (
    ar: 'كل حصص الباقة دي اتاخدت، فمفيش حاجة تتلغي. لو حصة منهم غلط، رجّعها من «آخر الحصص».',
    en: 'Every session of this package was taken, so nothing is left to cancel. If one was recorded by mistake, take it back.',
  ),
  'Billing.GivenBackMoreThanPaid': (
    ar: 'المبلغ ده أكبر من اللي اتدفع في الباقة.',
    en: 'This is more than what was paid for the package.',
  ),
  'Billing.PriceBelowPaid': (
    ar: 'السعر ده أقل من اللي اتدفع. لو الدفعة هي اللي غلط، صلّحها الأول من المدفوعات.',
    en: 'This price is below what was paid. If the payment is wrong, correct it first in the payments.',
  ),
  'Billing.TemplateSold.Conflict': (
    ar: 'الباقة دي اتباعت لأعضاء قبل كده. تقدر تخفيها بدل ما تمسحها.',
    en: 'Members already bought this package. You can hide it instead of deleting it.',
  ),
  'Billing.MemberDeletedAccount.Conflict': (
    ar: 'الحساب ده اتمسح، فمفيش حاجة تتباع عليه. اعمل حساب جديد بنفس الموبايل الأول.',
    en: 'This account was deleted, so nothing can be sold on it. Make a new account with the same phone first.',
  ),
  'Billing.CoachNotInGym': (
    ar: 'المدرب ده مابقاش في الجيم. اختر مدرب تاني.',
    en: 'This coach left the gym. Pick another coach.',
  ),
  'User.Email.AlreadyExists': _emailTaken,
  'User.EmailAlreadyExists': _emailTaken,
  'User.Phone.AlreadyExists': (
    ar: 'رقم الموبايل ده متسجل قبل كده باسم عضو تاني.',
    en: 'This phone number is already registered to another member.',
  ),
  'User.InvalidPhoneNumber': (
    ar: 'رقم الموبايل مش صحيح. اكتبه زي 01012345678.',
    en: 'The phone number is not valid. Write it like 01012345678.',
  ),
  'User.InvalidEmail': (ar: 'الإيميل مش صحيح. راجعه وجرّب تاني.', en: 'The email is not valid. Check it and try again.'),
  'User.SignInEmailMissing': (
    ar: 'الشخص ده مالوش إيميل يدخل بيه. اكتب إيميله الأول.',
    en: 'This person has no email to sign in with. Add their email first.',
  ),
  'User.EmailReservedForOtherRole': (
    ar: 'الإيميل ده مستخدم في حساب تاني (مدرب أو موظف أو مالك). استخدم إيميل مختلف.',
    en: 'This email is used by another account (a coach, staff or an owner). Use a different email.',
  ),
  'User.PhoneReservedForOtherRole': (
    ar: 'رقم الموبايل ده مستخدم في حساب تاني (مدرب أو موظف أو مالك). استخدم رقم مختلف.',
    en: 'This phone number is used by another account (a coach, staff or an owner). Use a different number.',
  ),
  'User.AlreadyActiveInAnotherGym': (
    ar: 'الشخص ده في جيم تاني دلوقتي. لازم الجيم التاني يعلّم إنه ساب الأول.',
    en: 'This person is in another gym now. That gym has to mark that they left first.',
  ),
  'User.AlreadyInGymInAnotherRole.Conflict': (
    ar: 'الشخص ده موجود في الجيم بدور تاني (مدرب أو موظف). استخدم رقم وإيميل مختلفين.',
    en: 'This person is already in this gym as a coach or staff. Use a different phone and email.',
  ),
  'User.AccountSuspended': (
    ar: 'الحساب ده موقوف. كلّم مدير الجيم أو الدعم.',
    en: 'This account is stopped. Please ask the gym manager or support.',
  ),
  'User.AccountDeleted': (
    ar: 'الحساب ده اتمسح. كلّم مدير الجيم أو الدعم.',
    en: 'This account was deleted. Please ask the gym manager or support.',
  ),
  'User.AlreadyLinkedToGym': _alreadyInGym,
  'User.InvalidCredentials': _wrongLogin,
  'Gyms.MemberAlreadyAdded': _alreadyInGym,
  'Gyms.MemberNumber.AlreadyExists': (
    ar: 'رقم العضوية ده مع عضو تاني. جرّب تاني.',
    en: 'This member number belongs to another member. Please try again.',
  ),
  'Gyms.InvalidCheckIn': _unknownMember,
  'Gyms.DuplicateCheckIn': _checkedInToday,
  'Gyms.MemberNotOnRoster': (
    ar: 'الشخص ده مابقاش عضو في الجيم. ضيفه تاني من الأعضاء الأول.',
    en: 'This person is not a member of this gym any more. Add them again from Members first.',
  ),
  'Gyms.KioskPinCurrentIncorrect': (ar: 'PIN الحالي غير صحيح.', en: 'The current PIN is not correct.'),
  'Gyms.KioskPinCurrentRequired': (ar: 'أدخل PIN الحالي.', en: 'Enter the current PIN.'),
  'Gyms.KioskPinNotSet': (ar: 'لا يوجد PIN مضبوط لهذا الجيم.', en: 'No PIN is set for this gym.'),
  'Gyms.MemberFrozen': _frozen,
  'Gyms.MemberAlreadyFrozen': (ar: 'العضوية متجمدة بالفعل.', en: 'The membership is already frozen.'),
  'Gyms.MemberNotFrozen': (ar: 'العضوية مش متجمدة.', en: 'The membership is not frozen.'),
  'Gyms.TrainerAlreadyAdded': (ar: 'المدرب مضاف للجيم بالفعل.', en: 'The coach is already added to this gym.'),
  'Gyms.TrainerAlreadyApproved': (ar: 'المدرب اتوافق عليه قبل كده.', en: 'This coach was already approved.'),
  'Gyms.TrainerAlreadyRejected': (ar: 'طلب المدرب ده اترفض قبل كده.', en: 'This coach request was already rejected.'),
  'Gyms.ClientsNeedACoach.Conflict': (
    ar: 'المدرب معاه عملاء لسه باقي لهم حصص. اختار مين هيكمل معاهم.',
    en: 'This coach has clients with sessions left. Pick who goes on with them.',
  ),
  'Gyms.NextCoachNotInGym': (
    ar: 'المدرب اللي اخترته مابقاش في الجيم. اختار مدرب تاني.',
    en: 'The coach you picked is no longer in the gym. Pick another one.',
  ),
  'Gyms.CannotLetGo.Forbidden': (
    ar: 'المالك بس اللي يقدر يعمل كده للمدير.',
    en: 'Only the owner can do this for a manager.',
  ),
  'Gyms.CannotLetGoOfYourself.Forbidden': (
    ar: 'مينفعش تعملها لنفسك. اطلبها من المالك.',
    en: 'You cannot do this for yourself. Ask the owner.',
  ),
  'User.StaffHere.AlreadyExists': (
    ar: 'الإيميل ده لموظف عندك بالفعل، هتلاقيه في صفحة الموظفون. لو محتاج كلمة مرور، دوس على المفتاح اللي جنب اسمه.',
    en: 'This email belongs to somebody already on your staff: see the Staff page. If they need a password, press the key next to their name.',
  ),
  'User.RegisteredCoachNotFound': (
    ar: 'مفيش مدرب سجّل بالرقم أو الإيميل ده. راجعه معاه، أو ضيفه من «إضافة مدرب».',
    en: 'No coach signed up with this phone or email. Check it with them, or use “Add Trainer”.',
  ),
  'User.AlreadyHasActiveMembership': (
    ar: 'الإيميل ده لموظف في جيم تاني دلوقتي. لو سابه، لازم الجيم التاني يعلّم إنه ساب الأول.',
    en: 'This email belongs to somebody working at another gym now. If they left it, that gym has to mark it first.',
  ),
  'Billing.Trial.AlreadyExists': (
    ar: 'العضو ده أخد حصص تجريبية مجانية قبل كده. التجربة مرة واحدة بس.',
    en: 'This member already had a free trial. A trial is given once.',
  ),
  'Billing.Coach.AlreadyExists': _hasCoach,
  'Billing.TemplateNotFound': (
    ar: 'الباقة دي مش موجودة أو اتشالت. اختار باقة تانية.',
    en: 'This package no longer exists. Pick another one.',
  ),
  'Scheduling.SessionNotDisputed': _sessionReviewed,
  'Scheduling.SessionNotRecorded.Conflict': (
    ar: 'الحصة دي رجعت للباقة قبل كده.',
    en: 'This session is already back in the package.',
  ),
  'FEATURE_DISABLED': _featureOff,
  'FEATURE_GATED': _featureOff,
  // The API's PLAN.LIMIT_EXCEEDED: no seat left for one more member, coach or desk account.
  'STORAGE_LIMIT': (
    ar: 'الباقة اللي الجيم مشترك فيها وصلت لأقصى عدد مسموح. كلّم جيم 360 عشان تكبّرها.',
    en: "Your gym's plan has reached its limit. Contact Gym 360 to upgrade it.",
  ),
  'GYM_SUSPENDED': (ar: 'حساب الجيم موقوف مؤقتًا. كلّم الدعم.', en: 'The gym account is suspended. Please contact support.'),
  'PARSE_ERROR': (
    ar: 'ماقدرناش نقرا رد السيرفر. حدّث التطبيق، ولو المشكلة فضلت كلّم الدعم.',
    en: "The server's answer could not be read. Update the app, and contact support if it keeps happening.",
  ),
  'NO_SESSION': _sessionEnded,
  'NO_USER': _sessionEnded,
  'NO_ACTIVE_GYM': _noGym,
};

const _Wording _emailTaken = (
  ar: 'الإيميل ده متسجل قبل كده باسم حد تاني. استخدم إيميل مختلف.',
  en: 'This email is already registered to someone else. Use a different email.',
);

/// Sentences older servers send without a code, and the ones the app raises itself.
const Map<String, _Wording> _byMessage = {
  'This member already has a coach with sessions left. Assign a new coach after those sessions are used.': _hasCoach,
  'The provided credentials are invalid.': _wrongLogin,
  'The member is already added to this gym.': _alreadyInGym,
  'The check-in is invalid.': _unknownMember,
  'A check-in already exists for this member today.': _checkedInToday,
  "The member's membership is frozen and cannot check in.": _frozen,
  'Only a session the trainee disputed can be reversed.': _sessionReviewed,
  'Feature requires Business plan': (ar: 'هذه الميزة تتطلب باقة Business.', en: 'This feature needs the Business plan.'),
  'No active gym selected': _noGym,
  'Not authenticated': _sessionEnded,
};
