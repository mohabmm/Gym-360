import type { Locale } from './locale';
import type { NetStatus } from './net-status';
import { arabicCount, type ArabicForms } from './utils';

/**
 * The server says why it refused in English only. In Arabic the reason is looked up by the server's own
 * code (the words are those of the phone app), then by its sentence, then by the kind of refusal. A reason
 * nobody translated never reaches an Arabic page in English.
 */
const EMAIL_TAKEN = 'الإيميل ده متسجل قبل كده باسم حد تاني. استخدم إيميل مختلف.';
const SESSION_OVER = 'انتهت الجلسة. سجّل الدخول تاني.';
const MINUTES: ArabicForms = ['دقيقة', 'دقيقتين', 'دقايق', 'دقيقة'];
const ALREADY_IN_GYM = 'العضو مضاف للجيم بالفعل.';
export const FEATURE_OFF = 'الخاصية دي مش مفعّلة للجيم.';
const PACKAGE_GONE = 'الباقة دي مش موجودة أو اتشالت. اختار باقة تانية.';
const GYM_GONE = 'الجيم ده مش موجود.';
const DETAILS_WRONG = 'البيانات مش مظبوطة. راجعها وجرّب تاني.';
const ALREADY_DONE = 'العملية دي اتعملت قبل كده، أو بتتعارض مع حاجة موجودة.';

const BY_CODE: Record<string, string> = {
  // Packages and money
  'Billing.PaidMoreThanOwed': 'المبلغ أكبر من الباقي على الباقة.',
  'Billing.PackageMoney.Conflict': 'اتسجلت فلوس على الباقة دي من شوية. راجع المكتوب تحت قبل ما تسجّل تاني.',
  'Billing.PackageSessions.Conflict': 'عدد الحصص الباقية اتغيّر من شوية. راجع الأرقام، وبعدين دوس تاني.',
  'Billing.PackageCancelled.Conflict': 'الباقي من الباقة دي اتلغى خلاص. هتلاقي مين وليه مكتوبين على الباقة.',
  'Billing.MoneyGivenBack.Conflict': 'جزء من الفلوس دي رجع للعضو. صلّح اللي رجع الأول.',
  'Billing.SessionUnderReview.Conflict': 'فيه حصة من الباقة دي عليها اعتراض مستني رد. رد عليه الأول.',
  'Billing.NothingLeftToCancel': 'حصص الباقة دي اتاخدت كلها، فمفيش حاجة تتلغي.',
  'Billing.PackageNotCancelled': 'الفلوس بترجع لباقة اتلغى الباقي منها. الغي الباقي الأول.',
  'Billing.GivenBackMoreThanPaid': 'المبلغ أكبر من اللي اتدفع في الباقة.',
  'Billing.PriceBelowPaid': 'المكتوب إنه اتدفع أكبر من السعر ده. صلّح الدفعة الأول.',
  'Billing.TrialHasNoPrice': 'التجربة المجانية مالهاش سعر. الغيها وبيع باقة بدالها.',
  'Billing.TemplateSold.Conflict': 'الباقة دي اتباعت لأعضاء قبل كده. تقدر تخفيها بدل ما تمسحها.',
  'Billing.CoachNotInGym': 'المدرب ده مابقاش في الجيم. اختار مدرب تاني.',
  'Billing.Trial.AlreadyExists': 'العضو ده أخد حصص تجريبية مجانية قبل كده. التجربة مرة واحدة بس.',
  'Billing.Coach.AlreadyExists': 'العضو ده لسه معاه حصص مع مدرب. تقدر تعيّن مدرب تاني بعد ما الحصص دي تخلص.',
  'Billing.MemberDeletedAccount.Conflict': 'الحساب ده اتمسح، فمفيش حاجة تتباع عليه. اعمل حساب جديد بنفس الموبايل الأول.',
  'Billing.TemplateNotFound': PACKAGE_GONE,
  'Billing.PackageTemplateNotFound': PACKAGE_GONE,
  'Billing.PackageNotFound': 'الباقة دي مش موجودة.',
  'Billing.PackageExhausted': 'حصص الباقة دي خلصت.',
  'Billing.PackageExpired': 'مدة الباقة دي انتهت.',
  'Billing.PaymentAlreadyVoided': 'الدفعة دي ملغية بالفعل.',
  'Billing.PaymentNotFound': 'الدفعة دي مش موجودة.',
  'Billing.InvalidPaymentMethod': 'طريقة الدفع دي مش مظبوطة. اختار طريقة تانية.',
  'Billing.PackageInterest.NotOpen': 'الطلب ده اتقفل بالفعل.',
  'Billing.PackageInterestNotFound': 'الطلب ده مش موجود.',
  'Billing.PlanNotFound': 'الخطة دي مش موجودة.',
  'Billing.PlanCodeAlreadyExists': 'فيه خطة بنفس الكود ده.',
  'Billing.FeatureCodeAlreadyExists': 'فيه خاصية بنفس الكود ده.',
  'Billing.CannotDeletePlanWithActiveSubscriptions': 'فيه جيمات مشتركة في الخطة دي، فماينفعش تتمسح.',
  'Billing.GymAlreadySubscribed': 'الجيم مشترك بالفعل.',
  // People
  'User.Email.AlreadyExists': EMAIL_TAKEN,
  'User.EmailAlreadyExists': EMAIL_TAKEN,
  'User.Phone.AlreadyExists': 'رقم الموبايل ده متسجل قبل كده باسم حد تاني.',
  'User.InvalidPhoneNumber': 'رقم الموبايل مش صحيح. اكتبه زي 01012345678.',
  'User.InvalidEmail': 'الإيميل مش صحيح. راجعه وجرّب تاني.',
  'User.SignInEmailMissing': 'الشخص ده مالوش إيميل يدخل بيه. اكتب إيميله الأول.',
  'User.EmailReservedForOtherRole': 'الإيميل ده مستخدم في حساب تاني (مدرب أو موظف أو مالك). استخدم إيميل مختلف.',
  'User.PhoneReservedForOtherRole': 'رقم الموبايل ده مستخدم في حساب تاني (مدرب أو موظف أو مالك). استخدم رقم مختلف.',
  'User.AlreadyActiveInAnotherGym': 'الشخص ده مشترك في جيم تاني دلوقتي. لازم يتشال من الجيم التاني الأول.',
  'User.AlreadyHasActiveMembership': 'الشخص ده مشترك في جيم دلوقتي. كل شخص بيبقى في جيم واحد بس.',
  'User.AlreadyInGymInAnotherRole.Conflict': 'الشخص ده موجود في الجيم بدور تاني (مدرب أو موظف). استخدم رقم وإيميل مختلفين.',
  'User.AccountSuspended': 'الحساب ده موقوف. كلّم مدير الجيم أو فريق جيم 360.',
  'User.AccountDeleted': 'الحساب ده اتمسح. كلّم مدير الجيم أو فريق جيم 360.',
  'User.AlreadyLinkedToGym': ALREADY_IN_GYM,
  'User.StaffHere.AlreadyExists': 'الإيميل ده لموظف عندك بالفعل. لو محتاج كلمة مرور، اديله واحدة جديدة من صفحة الموظفين.',
  'User.RegisteredCoachNotFound': 'مفيش مدرب سجّل بالرقم أو الإيميل ده. راجعه معاه.',
  'User.InvalidCredentials': 'الإيميل أو كلمة المرور مش صح.',
  'User.NotFound': 'الشخص ده مش موجود.',
  'User.WeakPassword': 'كلمة المرور ضعيفة. اختار واحدة أطول.',
  'User.PasswordIsTheSharedOne': 'دي كلمة المرور اللي الكل بيبدأ بيها. اختار واحدة غيرها.',
  'User.PasswordNotChanged': 'اختار كلمة مرور غير الحالية.',
  // The gym
  'Gyms.MemberAlreadyAdded': ALREADY_IN_GYM,
  'Gyms.MemberNotFound': 'العضو ده مش موجود في الجيم.',
  'Gyms.MemberNotOnRoster': 'الشخص ده مابقاش عضو في الجيم. ضيفه تاني من الأعضاء الأول.',
  'Gyms.MemberNumber.AlreadyExists': 'رقم العضوية ده مع عضو تاني. جرّب تاني.',
  'Gyms.InvalidCheckIn': 'العضو مش موجود. اتأكد من الرقم وجرّب تاني.',
  'Gyms.DuplicateCheckIn': 'حضور العضو ده اتسجل النهارده بالفعل.',
  'Gyms.MemberFrozen': 'عضوية العضو ده مجمدة، فماينفعش يتسجل حضوره.',
  'Gyms.TrainerAlreadyAdded': 'المدرب مضاف للجيم بالفعل.',
  'Gyms.TrainerAlreadyApproved': 'المدرب اتوافق عليه قبل كده.',
  'Gyms.TrainerAlreadyRejected': 'طلب المدرب ده اترفض قبل كده.',
  'Gyms.ClientsNeedACoach.Conflict': 'المدرب معاه عملاء لسه باقي لهم حصص. اختار مين هيكمل معاهم.',
  'Gyms.NextCoachNotInGym': 'المدرب اللي اخترته مابقاش في الجيم. اختار مدرب تاني.',
  'Gyms.CannotLetGo.Forbidden': 'المالك بس اللي يقدر يعمل كده للمدير.',
  'Gyms.CannotLetGoOfYourself.Forbidden': 'مينفعش تعملها لنفسك. اطلبها من المالك.',
  'Gyms.TrainerNotFound': 'المدرب ده مش موجود في الجيم.',
  'Gyms.StaffAlreadyExists': 'الشخص ده موظف في الجيم بالفعل.',
  'Gyms.InvalidRate': 'سعر الحصة من 0 لـ 10,000 جنيه.',
  'Gyms.KioskPinCurrentIncorrect': 'الـ PIN الحالي مش صح.',
  'Gyms.KioskPinCurrentRequired': 'اكتب الـ PIN الحالي الأول.',
  'Gyms.KioskPinNotSet': 'مفيش PIN مضبوط للجيم.',
  'Gyms.ClassFull': 'الكلاس كامل العدد.',
  'Gyms.ClassNotFound': 'الكلاس ده مش موجود أو متوقف.',
  'Gyms.ClassAlreadyBooked': 'العضو محجوز له في الكلاس ده بالفعل.',
  'Gyms.AnnouncementNotFound': 'الإعلان ده مش موجود.',
  'Gyms.InvalidDateRange': 'تاريخ النهاية لازم يكون بعد تاريخ البداية.',
  'Gyms.DataImportFileTooLarge': 'الملف أكبر من 10 ميجا.',
  'Gyms.DataImportInvalidFile': 'الملف فاضي أو نوعه مش مدعوم.',
  'Gyms.DataImportJobNotFound': 'عملية الاستيراد دي مش موجودة.',
  'Gyms.DataImportReportNotFound': 'ملف الأخطاء مابقاش محفوظ. ارفع شيت بالصفوف اللي ما اتضافتش بس عشان يطلع ملف جديد.',
  'Gyms.NotFound': GYM_GONE,
  'Gyms.AlreadyActive': 'الجيم شغال بالفعل.',
  'Gyms.AlreadySuspended': 'الجيم موقوف بالفعل.',
  'Gyms.GymCodeAlreadyExists': 'فيه جيم بنفس الكود ده.',
  'Gyms.GymTerminated': 'الجيم ده اتقفل نهائي.',
  'Gyms.NotApproved': 'الجيم ده مش شغال دلوقتي.',
  GYM_SUSPENDED: 'حساب الجيم موقوف مؤقتًا. كلّم فريق جيم 360.',
  // Training, stories, chat, points
  'Training.PlanTemplate.Forbidden': 'مش مسموح لك تعدّل القالب ده.',
  'Training.PlanTemplateNotFound': 'القالب ده مش موجود.',
  'Training.PlanSettings.Forbidden': 'المالك أو المدير بس اللي يقدر يغيّر الإعدادات دي.',
  'Training.DuplicateExerciseName': 'فيه تمرين بنفس الاسم ده.',
  'Training.ExerciseNotFound': 'التمرين ده مش موجود.',
  'Training.PlanUnlock.NotFound': 'المدرب ده مالوش باقة مع العضو ده.',
  'Scheduling.SessionNotDisputed': 'الحصة دي اتراجعت خلاص.',
  'Scheduling.SessionNotRecorded.Conflict': 'الحصة دي مش محسوبة: اترجّعت قبل كده أو ما حصلتش.',
  'Scheduling.SessionNotFound': 'الحصة دي مش موجودة.',
  'Progress.StoryNotFound': 'القصة دي مابقتش موجودة.',
  'Progress.StoryNotPending': 'القصة دي اتراجعت خلاص.',
  'Communication.ConversationNotFound': 'المحادثة دي مش موجودة.',
  'Communication.MessageTooLong': 'الرسالة أطول من 4000 حرف.',
  'Gamification.TestimonialNotFound': 'الرأي ده مش موجود.',
  'Media.Empty': 'الملف فاضي.',
  'Media.TooLarge': 'الصورة لازم تكون أقل من 8 ميجا.',
  'Media.UnsupportedType': 'الصورة لازم تكون JPG أو PNG أو WebP.',
  // The platform's own team
  'AdminUser.CannotChangeOwnStatus': 'ماينفعش توقف أو ترجّع حسابك انت.',
  'AdminUser.CannotDeleteLastSuperAdmin.Conflict': 'ده آخر سوبر أدمن. خلي حد تاني سوبر أدمن الأول.',
  'AdminUser.CannotDeleteSelf': 'ماينفعش تمسح حسابك انت.',
  'AdminUser.CannotReactivateDeleted.Conflict': 'حساب اتمسح ماينفعش يرجع.',
  'AdminUser.OwnerHasGyms.Conflict': 'المالك ده لسه عنده جيمات. امسحها أو انقلها لحد تاني الأول.',
  'FeatureFlags.GymNotFound': GYM_GONE,
  'SelectGym.Forbidden': 'الجيم ده مش بتاعك.',
  'SelectGym.NotFound': GYM_GONE,
  // Everywhere
  FEATURE_DISABLED: FEATURE_OFF,
  FEATURE_GATED: FEATURE_OFF,
  'PLAN.FEATURE_NOT_AVAILABLE': FEATURE_OFF,
  'PLAN.LIMIT_EXCEEDED': 'الباقة اللي الجيم مشترك فيها وصلت لأقصى عدد مسموح. كلّم فريق جيم 360 عشان تكبّرها.',
};

/** Reasons that name something typed: the sentence around it is translated, the thing stays as it is. */
const BY_SENTENCE: [RegExp, (...parts: string[]) => string][] = [
  [/^"(.*)": sets must be/, (name) => `«${name}»: المجموعات من 1 لـ 20.`],
  [/^"(.*)": give either reps or a time/, (name) => `«${name}»: اكتب العدات أو الوقت.`],
  [/^"(.*)": reps is too long/, (name) => `«${name}»: العدات طويلة زيادة.`],
  [/^"(.*)": time must be/, (name) => `«${name}»: الوقت من 1 لـ 3600 ثانية.`],
  [/^"(.*)": rest must be/, (name) => `«${name}»: الراحة من 0 لـ 900 ثانية.`],
  [/^"(.*)": target weight/, (name) => `«${name}»: الوزن من 0 لـ 500 كيلو.`],
  [/^"(.*)": RPE must be/, (name) => `«${name}»: درجة المجهود من 1 لـ 10.`],
  [/^"(.*)": notes are too long/, (name) => `«${name}»: الملاحظات طويلة زيادة.`],
  [/^"(.*)": the video link must be a web address/, (name) => `«${name}»: رابط الفيديو لازم يكون عنوان موقع يبدأ بـ https.`],
  [/^"(.*)" needs 1 to (\d+) exercises/, (day, most) => `«${day}» محتاج من تمرين لـ ${most} تمرين.`],
  [/^Every exercise needs a name/, () => 'كل تمرين محتاج اسم.'],
  [/^Every workout day needs a name/, () => 'كل يوم تمرين محتاج اسم.'],
  [/^Every week has 1 to (\d+) workout days/, (most) => `كل أسبوع فيه من يوم لـ ${most} أيام تمرين.`],
  [/^A plan has 1 to (\d+) weeks/, (most) => `الخطة من أسبوع لـ ${most} أسبوع.`],
  [/^The gym needs a name/, () => 'اكتب اسم الجيم.'],
  [/phone number is (?:not valid|too short)/i, () => 'رقم التليفون مش صحيح. اكتبه زي 01012345678.'],
  [/valid email address is required/i, () => BY_CODE['User.InvalidEmail']!],
  [/name (?:cannot exceed|is too long)/i, () => 'الاسم طويل زيادة. اختصره وجرّب تاني.'],
  [/^SessionCount must be between (\d+) and (\d+)/, (least, most) => `عدد الحصص من ${least} لـ ${most}.`],
  [/^A trial has/, () => 'التجربة المجانية من حصة لـ 20 حصة.'],
  [/account has been suspended/, () => BY_CODE['User.AccountSuspended']!],
  [/account has been deleted/, () => BY_CODE['User.AccountDeleted']!],
  [/no longer part of this gym/, () => 'حسابك مابقاش في الجيم ده. كلّم مدير الجيم عشان يضيفك تاني.'],
  [/^Too many wrong tries\. Wait (\d+)/, (minutes) => `كلمة المرور اتكتبت غلط كذا مرة. استنى ${arabicCount(Number(minutes), MINUTES)} وجرّب تاني.`],
  [/^Gym not found|^The gym was not found/, () => GYM_GONE],
  [/^This member already has a coach with sessions left/, () => BY_CODE['Billing.Coach.AlreadyExists']!],
];

const BY_STATUS: Record<number, string> = {
  400: DETAILS_WRONG,
  401: SESSION_OVER,
  403: 'مش مسموح لك تعمل ده.',
  404: 'اللي بتدوّر عليه مش موجود.',
  408: 'السيرفر مابيردّش. جرّب تاني.',
  409: ALREADY_DONE,
  413: 'الملف كبير زيادة.',
  422: DETAILS_WRONG,
  429: 'طلبات كتير ورا بعض. استنى شوية وجرّب تاني.',
  500: 'حصلت مشكلة في السيرفر. جرّب تاني بعد شوية.',
};

const NO_CONNECTION: Record<Locale, string> = {
  ar: 'مفيش اتصال بالسيرفر. اتأكد من النت وجرّب تاني.',
  en: 'No connection to the server. Check the internet and try again.',
};

/** What was found to be in the way of a call that got no answer. */
const IN_THE_WAY: Record<Exclude<NetStatus, 'online'>, Record<Locale, string>> = {
  noNetwork: { ar: 'مفيش نت. جرّب تاني لما يرجع.', en: 'No internet. Connect and try again.' },
  noInternet: { ar: 'مفيش نت. جرّب تاني لما يرجع.', en: 'No internet. Connect and try again.' },
  serverDown: { ar: 'السيرفر فيه مشكلة دلوقتي. جرّب تاني كمان شوية.', en: 'The server has a problem right now. Please try again shortly.' },
};

const HAS_ARABIC = /[\u0600-\u06FF]/;

export interface Refusal {
  code?: string;
  message?: string;
  status?: number;
}

function bySentence(message: string): string | undefined {
  for (const [sentence, say] of BY_SENTENCE) {
    const found = sentence.exec(message);
    if (found) return say(...found.slice(1));
  }
  return undefined;
}

const codeOf = (code: string | undefined) => (code?.startsWith('FEATURE_DISABLED') ? 'FEATURE_DISABLED' : code ?? '');

/** The Arabic words for a refusal, or undefined when only its status is known and that says nothing. */
function inArabic({ code, message = '', status = 0 }: Refusal): string | undefined {
  if (HAS_ARABIC.test(message)) return message;
  return BY_CODE[codeOf(code)] ?? bySentence(message) ?? BY_STATUS[status >= 500 ? 500 : status];
}

/** Why the server refused, in the language of the page; undefined when it gave no reason worth showing. */
export function refusalWords(refusal: Refusal, locale: Locale): string | undefined {
  return locale === 'ar' ? inArabic(refusal) : refusal.message || undefined;
}

export const noConnectionWords = (locale: Locale) => NO_CONNECTION[locale];

interface FailedCall {
  name?: string;
  code?: string;
  net?: NetStatus;
  request?: unknown;
  response?: { status?: number; data?: { errors?: { code?: string; message?: string }[] | null } };
}

/** What the browser calls a request that got no answer. */
const NEVER_ARRIVED = ['ERR_NETWORK', 'ECONNABORTED', 'ERR_CANCELED'];

const firstReason = ({ data }: NonNullable<FailedCall['response']>) => data?.errors?.[0];

/** The words for a call that got no answer; undefined for an error of the page itself. */
function noAnswerWords({ name, code = '', net = 'online' }: FailedCall, locale: Locale) {
  if (net !== 'online') return IN_THE_WAY[net][locale];
  return NEVER_ARRIVED.includes(code) || name === 'SiteAway' ? NO_CONNECTION[locale] : undefined;
}

/** Why a call to the server failed, in the language of the page; undefined when there is nothing to say about it. */
export function failureWords(error: unknown, locale: Locale): string | undefined {
  const failed = (error ?? {}) as FailedCall;
  const { response, net = 'online' } = failed;
  // A proxy's page in place of the answer: the server behind it is stopped.
  if (!response || net !== 'online') return noAnswerWords(failed, locale);
  return refusalWords({ ...firstReason(response), status: response.status }, locale);
}
