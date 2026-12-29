using K = GymApp.Common.Application.FeatureFlags.FeatureKeys;

namespace GymApp.Common.Application.FeatureFlags;

/// <summary>
/// The single code-defined list of feature flags. It is upserted into <c>feature_flags.features</c>
/// on startup; a new entry here shows up in the Super Admin dashboard and in every gym's resolved
/// flags (OFF unless a preset or override turns it on).
/// Always-on platform areas (auth, profiles, coach assignment, notifications, settings) are not flags.
/// </summary>
public static class FeatureRegistry
{
    public const string PtModulePreset = "pt_module";
    public const string BusinessPreset = "business";

    private const FeatureApps Mobile = FeatureApps.Trainee | FeatureApps.Trainer;
    private const FeatureApps Staff = FeatureApps.StaffMobile | FeatureApps.StaffWeb;

    public static IReadOnlyList<FeatureDefinition> All { get; } = new List<FeatureDefinition>
    {
        // ---- PT module (ON) ----
        Pt(K.PtTrialSessions, FeatureApps.All, new(
            "Trial sessions", "الحصص التجريبية",
            "Free trial session package; the desk assigns a coach.",
            "باقة حصص تجريبية مجانية، ويحدد الاستقبال المدرب.")),
        Pt(K.PtProgressMeasurements, FeatureApps.All, new(
            "Progress measurements", "قياسات التقدم",
            "Coach records measurements from session 1; trainee sees progress.",
            "يسجل المدرب القياسات من الحصة الأولى ويرى المتدرب تقدمه.")),
        Pt(K.PtTrialEndAlerts, FeatureApps.Trainer | Staff, new(
            "Trial end alerts", "تنبيهات نهاية التجربة",
            "Alert coach and desk at the last free session, plus a 'finished trial, not converted' list.",
            "تنبيه المدرب والاستقبال عند آخر حصة مجانية، وقائمة بمن أنهى التجربة ولم يشترك.")),
        Pt(K.PtPackages, FeatureApps.All, new(
            "PT packages", "باقات التدريب الشخصي",
            "Paid PT packages with a remaining-sessions counter.",
            "باقات تدريب شخصي مدفوعة مع عداد الحصص المتبقية.")),
        Pt(K.PtDualSessionLogging, Mobile | Staff, new(
            "Session logging", "تسجيل الحصص",
            "Coach logs a session in one or two taps; trainee confirms.",
            "يسجل المدرب الحصة بضغطة أو ضغطتين ويؤكدها المتدرب.")),
        Pt(K.PtRenewalReminders, FeatureApps.All, new(
            "Renewal reminders", "تذكيرات التجديد",
            "Reminders at 3 sessions left and 1 session left.",
            "تذكير عند بقاء 3 حصص وعند بقاء حصة واحدة.")),
        Pt(K.PtOwnerDashboard, Staff, new(
            "PT owner dashboard", "لوحة المالك للتدريب الشخصي",
            "Trial-to-paid conversion per coach, renewals and sessions logged.",
            "نسبة التحويل من التجربة إلى الاشتراك لكل مدرب، والتجديدات، والحصص المسجلة.")),
        Pt(K.PtTrialRecap, FeatureApps.Trainer | FeatureApps.Trainee, new(
            "Trial recap", "ملخص الحصص التجريبية",
            "After the trial the coach sends the trainee a short plan and a recommended session count (no price).",
            "بعد التجربة يرسل المدرب للمتدرب خطة قصيرة وعدد الحصص المقترح (بدون سعر).")),
        Pt(K.PtPackageInterest, FeatureApps.All, new(
            "Package interest", "طلبات الاهتمام بالباقات",
            "Trainee taps 'I'm interested'; the desk and coach get a lead to follow up and sell the package.",
            "يضغط المتدرب 'مهتم' فيصل للاستقبال والمدرب طلب لمتابعته وبيع الباقة.")),
        Pt(K.PtTrialFollowUps, FeatureApps.Trainee, new(
            "Trial follow-ups", "متابعة ما بعد التجربة",
            "Reminds the trainee when the trial ends, after 3 days and after 12 days if they have not subscribed.",
            "تذكير المتدرب عند انتهاء التجربة وبعد 3 أيام وبعد 12 يومًا إن لم يشترك.")),
        Pt(K.PtExerciseProgress, Mobile, new(
            "Exercise progress", "تقدم التمارين",
            "Coach records sets, reps, weight, a note and the next target per exercise; trainee sees every number from the trial, then from paid sessions.",
            "يسجل المدرب المجموعات والعدات والوزن وملاحظة والهدف القادم لكل تمرين، ويرى المتدرب كل الأرقام من الحصص التجريبية ثم من الحصص المدفوعة.")),

        Pt(K.PtTrainingPlan, FeatureApps.All, new(
            "Training plans", "خطط التدريب",
            "Coach assigns a multi-week plan from a template; the trainee follows today's workout on the days without the coach, even offline.",
            "يعطي المدرب المتدرب خطة لعدة أسابيع من قالب، ويتابع المتدرب تمرين اليوم في الأيام التي لا يحضر فيها المدرب، حتى بدون إنترنت.")),
        Pt(K.PtPlanAssignment, FeatureApps.Trainer | FeatureApps.Trainee, new(
            "Give plans to members", "إعطاء الخطط للأعضاء",
            "When on, coaches give members a plan they follow in the app. When off, plans are the coach's own library: they start a session's exercises from one, but members get no plan.",
            "عند التفعيل يدّي المدرب للعضو خطة يتابعها في التطبيق. عند الإيقاف الخطط مكتبة للمدرب بس: يبدأ منها تمارين الحصة، والعضو ما ياخدش خطة.")),
        // ---- Opt-in pilots (OFF in every preset) ----
        new(K.MemFirstMonthChallenge, "mem",
            new FeatureText("First-month challenge", "تحدي الشهر الأول",
                "New members who complete the target number of plan workouts in their first month earn a reward from the gym.",
                "العضو الجديد الذي يُكمل عدد تمارين الخطة المطلوب في شهره الأول يحصل على مكافأة من الجيم."),
            FeatureApps.All, InPtModule: false, OptIn: true),
        new(K.PtStarterPlan, "pt",
            new FeatureText("3-day starter plan & unlocked programs", "خطة البداية 3 أيام والبرامج المفتوحة",
                "The coach is notified when the desk assigns them a member and starts with a 3-day plan. When the member stops coming, the staff unlock one week or 30 days from the templates and ready programs (plan and diet) to bring them back.",
                "يصل للمدرب إشعار عند تعيين عضو له ويبدأ بخطة 3 أيام. ولما العضو يغيب، يفتح الموظفون أسبوع أو 30 يوم من القوالب والبرامج الجاهزة (خطة وأكل) عشان يرجع الجيم."),
            FeatureApps.Trainer | Staff, InPtModule: false, OptIn: true),
        new(K.PtPlanFourWeeks, "pt",
            new FeatureText("4-week plans", "خطط 4 أسابيع",
                "Plans are one week by default. When on, the coach can also give a 4-week plan; ready programs are cut to 4 weeks.",
                "الخطط أسبوع واحد بشكل افتراضي. عند التفعيل يقدر المدرب يدي خطة 4 أسابيع، والبرامج الجاهزة تتقص لـ 4 أسابيع."),
            FeatureApps.Trainer | FeatureApps.Trainee | Staff, InPtModule: false, OptIn: true),
        new(K.PtPlanThreeDays, "pt",
            new FeatureText("3-day plans", "خطط 3 أيام",
                "Plans are one week by default. When on, the coach can also give a 3-day plan of at most 3 workout days.",
                "الخطط أسبوع واحد بشكل افتراضي. عند التفعيل يقدر المدرب يدي خطة 3 أيام بحد أقصى 3 أيام تمرين."),
            FeatureApps.Trainer | FeatureApps.Trainee | Staff, InPtModule: false, OptIn: true),
        new(K.PtPackageScan, "pt",
            new FeatureText("Scan the price sheet", "مسح ورقة الأسعار",
                "Staff photograph the gym's printed price sheet; the PT packages on it (sessions, price, valid days) are read on the phone and added after review.",
                "الموظف يصوّر ورقة أسعار الجيم، والتطبيق يقرا باقات التدريب الشخصي منها (الحصص والسعر ومدة الصلاحية) ويضيفها بعد المراجعة."),
            Staff, InPtModule: false, OptIn: true),
        new(K.PtStrengthWins, "pt",
            new FeatureText("Coach's note on My Progress", "رسالة الكابتن في تقدمي",
                "The member's My Progress opens with the coach's latest session note, and empty counters are hidden until there is something to show.",
                "صفحة تقدمي عند العضو تبدأ بآخر رسالة من الكابتن بعد الحصة، والعدادات الفاضية تختفي لحد ما يبقى فيها أرقام."),
            FeatureApps.Trainee, InPtModule: false, OptIn: true),
        new(K.PtGoalRoadmap, "pt",
            new FeatureText("Goal & date roadmap", "الهدف والمعاد",
                "The member sets a goal with a date (wedding, summer, Ramadan…) and sees a week-by-week roadmap with the expected result. The coach can set the expected range; otherwise a safe automatic estimate is shown.",
                "العضو يحدد هدفه بمعاد (فرح، صيف، رمضان…) ويشوف خطة بالأسابيع والنتيجة المتوقعة. الكابتن يقدر يحدد النتيجة المتوقعة، وإلا بيظهر تقدير تلقائي آمن."),
            FeatureApps.Trainer | FeatureApps.Trainee, InPtModule: false, OptIn: true),
        new(K.PtSuccessStories, "pt",
            new FeatureText("Member success stories", "قصص نجاح الأعضاء",
                "Members choose to share a before/after from their own progress photos; staff approve it, then new members with the same goal see it.",
                "العضو يختار يشارك صورة قبل وبعد من صور تقدمه، والموظفين يوافقوا عليها، وبعدها الأعضاء الجدد بنفس الهدف يشوفوها."),
            FeatureApps.Trainee | Staff, InPtModule: false, OptIn: true),
        new(K.PtVoiceSessionLog, "pt",
            new FeatureText("Voice session report", "تقرير الحصة بالصوت",
                "After a session the coach records a short voice note; the member hears it and reads it as text inside the session pages.",
                "بعد الحصة الكابتن يسجل رسالة صوتية قصيرة، والعضو يسمعها ويقراها مكتوبة جوه صفحات الحصة."),
            FeatureApps.Trainer | FeatureApps.Trainee, InPtModule: false, OptIn: true),
        // ---- PT later phase (OFF) ----
        Off(K.PtMonthlyReport, "pt", FeatureApps.All, new(
            "Monthly progress report", "تقرير التقدم الشهري",
            "Monthly progress report with the gym logo, shareable on WhatsApp.",
            "تقرير تقدم شهري بشعار الجيم قابل للمشاركة على واتساب.")),
        Off(K.PtCoachRatings, "pt", FeatureApps.Trainee | Staff | FeatureApps.Trainer, new(
            "Coach ratings", "تقييمات المدربين",
            "Anonymous combined coach ratings, owner only, shown after at least 5 ratings.",
            "تقييمات مجمعة ومجهولة للمدربين، للمالك فقط، تظهر بعد 5 تقييمات على الأقل.")),
        Off(K.PtCoachPerformance, "pt", Staff, new(
            "Coach performance", "أداء المدرب",
            "Per-coach page with conversion, renewals and sessions.",
            "صفحة لكل مدرب بنسبة التحويل والتجديدات والحصص.")),

        // ---- Settings ----
        new(K.PtAutoExpiry, "pt",
            new FeatureText("Auto-expire packages", "انتهاء الباقات تلقائيًا",
                "When on, packages with an expiry date expire automatically. When off, sessions never expire.",
                "عند التفعيل تنتهي الباقات ذات تاريخ الانتهاء تلقائيًا. عند الإيقاف لا تنتهي الحصص أبدًا."),
            Staff, InPtModule: false, FeatureKind.Setting),
        new(K.PtLateCancelPaysCoach, "pt",
            new FeatureText("Pay the coach for late cancels", "الكابتن ياخد حصة الإلغاء المتأخر",
                "When on, a coach earns their session rate when a member cancels too late. When off, the member still loses the session and the coach earns nothing.",
                "عند التفعيل ياخد الكابتن سعر الحصة لو العميل لغى متأخر. عند الإيقاف تتخصم الحصة من العميل والكابتن ما ياخدش عليها حاجة."),
            Staff, InPtModule: false, FeatureKind.Setting),
        new(K.PtDeskCorrections, "pt",
            new FeatureText("Reception corrects sales and sessions", "الريسبشن يلغي باقة أو يرجّع حصة",
                "When on, a receptionist can cancel what is left of a package sold by mistake, put its price right, and take back a session. When off, only the manager and the owner can.",
                "عند التفعيل يقدر الريسبشن يلغي الباقي من باقة اتباعت غلط، ويصلّح سعرها، ويرجّع حصة. عند الإيقاف ده للمدير والمالك بس."),
            Staff, InPtModule: true, FeatureKind.Setting),

        // ---- Every other module (OFF in pt_module) ----
        Off(K.GymMemberships, "gym", FeatureApps.Trainee | Staff, new(
            "Memberships", "الاشتراكات",
            "Membership plans, balances, freeze and unfreeze.",
            "خطط العضوية والأرصدة والتجميد.")),
        Off(K.GymAttendance, "gym", FeatureApps.Trainee | Staff, new(
            "Attendance & check-in", "الحضور وتسجيل الدخول",
            "QR and manual check-in, check-in log and kiosk.",
            "تسجيل الدخول بالرمز أو يدويًا وسجل الحضور وجهاز الاستقبال.")),
        Off(K.GymFinance, "gym", FeatureApps.Trainer | Staff, new(
            "Finance", "المالية",
            "Payments, receipts, revenue dashboards and trainer earnings.",
            "المدفوعات والإيصالات ولوحات الإيرادات وأرباح المدربين.")),
        Off(K.PaymentsInApp, "payments", FeatureApps.Trainee, new(
            "In-app payments", "الدفع داخل التطبيق",
            "Online payment inside the apps (no gateway is integrated yet).",
            "الدفع الإلكتروني داخل التطبيقات (لا توجد بوابة دفع مدمجة بعد).")),
        Off(K.Classes, "classes", FeatureApps.Trainee | Staff, new(
            "Group classes", "الحصص الجماعية",
            "Class schedule, booking, waitlist and attendance.",
            "جدول الحصص الجماعية والحجز وقائمة الانتظار والحضور.")),
        Off(K.SchedulingBooking, "scheduling", Mobile, new(
            "Session booking & availability", "حجز الحصص والمواعيد",
            "Trainee self-booking, coach availability, recurring sessions and leave.",
            "حجز المتدرب للحصص ومواعيد المدرب والحصص المتكررة والإجازات.")),
        Off(K.TrainingWorkouts, "training", FeatureApps.All, new(
            "Workouts & exercise library", "التمارين ومكتبة التمارين",
            "Workout builder, templates, assignments, workout logs and exercises.",
            "إنشاء التمارين والقوالب والتعيين وسجل التمارين ومكتبة التمارين.")),
        Off(K.TrainingPrograms, "training", Mobile, new(
            "Multi-week programs", "البرامج متعددة الأسابيع",
            "Progressive multi-week training programs.",
            "برامج تدريبية متدرجة لعدة أسابيع.")),
        Off(K.TrainingRemoteWorkout, "training", Mobile, new(
            "Remote workout", "التمرين عن بعد",
            "Coach activates guided workouts for clients.",
            "يفعّل المدرب تمارين موجهة لعملائه.")),
        Off(K.Nutrition, "nutrition", Mobile, new(
            "Nutrition", "التغذية",
            "Food log, water tracking and meal plans.",
            "سجل الطعام وتتبع الماء والخطط الغذائية.")),
        Off(K.ProgressPhotos, "progress", Mobile, new(
            "Progress photos", "صور التقدم",
            "Upload and compare transformation photos.",
            "رفع صور التحول ومقارنتها.")),
        Off(K.ProgressInBody, "progress", FeatureApps.Trainee, new(
            "InBody scan", "قراءة جهاز InBody",
            "Members scan their InBody result sheet; weight, height, body fat, muscle and water are filled in automatically.",
            "يصوّر العضو ورقة نتيجة InBody فتُسجَّل قيم الوزن والطول ونسبة الدهون والعضلات والماء تلقائياً.")),
        Off(K.GamificationStreaks, "gamification", FeatureApps.Trainee, new(
            "Streaks", "سلاسل الالتزام",
            "Attendance streaks and milestone notifications.",
            "سلاسل الالتزام وإشعارات الإنجاز.")),
        Off(K.CommunicationChat, "communication", Mobile | FeatureApps.StaffWeb, new(
            "Chat", "المحادثات",
            "In-app chat between trainees, coaches and staff.",
            "المحادثات داخل التطبيق بين المتدربين والمدربين والموظفين.")),
        Off(K.CommunicationAnnouncements, "communication", FeatureApps.All, new(
            "Announcements & broadcast", "الإعلانات والرسائل الجماعية",
            "Gym announcements and coach broadcast messages.",
            "إعلانات الجيم ورسائل المدرب الجماعية.")),
        Off(K.GamificationMemberLeaderboard, "gamification", FeatureApps.Trainee | Staff, new(
            "Member leaderboards", "لوحات صدارة الأعضاء",
            "Attendance, weight-loss and consistency leaderboards.",
            "لوحات صدارة للحضور وفقدان الوزن والالتزام.")),
        Off(K.CoachLeaderboard, "coach", FeatureApps.Trainer | Staff, new(
            "Coach leaderboard", "لوحة صدارة المدربين",
            "Monthly coach scores and coach of the month.",
            "نقاط المدربين الشهرية ومدرب الشهر.")),
        Off(K.CoachTestimonials, "coach", FeatureApps.Trainee | Staff, new(
            "Testimonials", "آراء العملاء",
            "Client testimonials and moderation.",
            "آراء العملاء ومراجعتها.")),
        Off(K.Analytics, "analytics", Staff, new(
            "Analytics", "التحليلات",
            "Gym analytics, peak hours, churn and the multi-gym owner view.",
            "تحليلات الجيم وأوقات الذروة ومعدل الانسحاب ولوحة المالك متعددة الفروع.")),
        Off(K.GymMemberRecords, "gym", FeatureApps.Trainer | Staff, new(
            "Member notes & onboarding", "ملاحظات العضو واستبيان البداية",
            "Coach and staff notes and the onboarding questionnaire.",
            "ملاحظات المدرب والموظفين واستبيان بداية الاشتراك.")),
        Off(K.GymBranding, "gym", FeatureApps.All, new(
            "Branding", "الهوية البصرية",
            "Custom logo, colors and white label.",
            "شعار وألوان مخصصة وعلامة خاصة.")),
        Off(K.GymDataImport, "gym", FeatureApps.StaffWeb, new(
            "Data import", "استيراد البيانات",
            "Import members, payments and packages from Excel, Odoo or Daftra.",
            "استيراد الأعضاء والمدفوعات والباقات من إكسل أو أودو أو دفترة.")),
        Off(K.StaffCustomPermissions, "staff", Staff, new(
            "Custom permissions", "صلاحيات مخصصة",
            "Editable permission matrix per staff role.",
            "مصفوفة صلاحيات قابلة للتعديل لكل دور.")),
        Off(K.IntegrationsApiAccess, "integrations", FeatureApps.None, new(
            "API access", "الوصول عبر API",
            "REST API for third-party integrations.",
            "واجهة برمجية للتكامل مع أنظمة أخرى.")),
    };

    private static readonly Dictionary<string, FeatureDefinition> ByKey =
        All.ToDictionary(d => d.Key, StringComparer.Ordinal);

    public static bool IsKnown(string key) => ByKey.ContainsKey(key);

    public static FeatureDefinition? Find(string key) => ByKey.GetValueOrDefault(key);

    /// <summary>Keys the <c>pt_module</c> preset turns on: also the client-side fail-safe defaults.</summary>
    public static IReadOnlyList<string> PtModuleDefaults { get; } =
        All.Where(d => d.InPtModule).Select(d => d.Key).ToList();

    private static FeatureDefinition Pt(string key, FeatureApps apps, FeatureText text) =>
        new(key, "pt", text, apps, InPtModule: true);

    private static FeatureDefinition Off(string key, string module, FeatureApps apps, FeatureText text) =>
        new(key, module, text, apps, InPtModule: false);
}
