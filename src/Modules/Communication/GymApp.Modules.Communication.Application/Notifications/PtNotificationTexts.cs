using System.Globalization;
using GymApp.Modules.Communication.Domain.ValueObjects;
using GymApp.Modules.Scheduling.IntegrationEvents;

namespace GymApp.Modules.Communication.Application.Notifications;

/// <summary>
/// Wording of the PT module's notifications (renewal reminders, trial alerts, session
/// confirmation), Arabic first with the English counterpart. See <see cref="NotificationTexts"/>.
/// </summary>
internal static class PtNotificationTexts
{
    private static readonly CultureInfo Inv = CultureInfo.InvariantCulture;

    public static NotificationText RenewalReminderForMember(int remaining) => remaining == 1
        ? new(
            "تبقت حصة واحدة",
            "تبقت لك حصة واحدة في باقتك. جدّد الآن حتى لا تتوقف عن التمرين.",
            "1 session left",
            "You have 1 session left in your package. Renew now to keep training.")
        : new(
            $"تبقت {remaining.ToString(Inv)} حصص",
            $"تبقت لك {remaining.ToString(Inv)} حصص في باقتك. فكّر في التجديد قريبًا.",
            $"{remaining.ToString(Inv)} sessions left",
            $"You have {remaining.ToString(Inv)} sessions left in your package. Consider renewing soon.");

    public static NotificationText RenewalReminderForStaff(string memberName, int remaining) => new(
        "تذكير بالتجديد",
        $"باقي {ArabicCount.Sessions(remaining)} في باقة {memberName}.",
        "Renewal reminder",
        $"{memberName} has {remaining.ToString(Inv)} session(s) left in their package.");

    public static NotificationText PackageFinishedForDesk(string memberName) => new(
        "باقة خلصت",
        $"خلصت باقة {memberName} ولسه مفيش باقة جديدة. ده وقت التواصل والتجديد.",
        "Package used up",
        $"{memberName} used the last session of their package and has no new one yet. A good time to get in touch.");

    public static NotificationText TrialLastSession(string memberName) => new(
        "آخر حصة تجريبية",
        $"الحصة القادمة هي آخر حصة مجانية لـ {memberName}. حان وقت عرض الباقات.",
        "Last free session",
        $"{memberName}'s next session is their last free one. Time to offer a package.");

    public static NotificationText TrialFinished(string memberName) => new(
        "انتهت الحصص التجريبية",
        $"أنهى {memberName} الحصص التجريبية ولم يشترك بعد.",
        "Trial finished",
        $"{memberName} finished the free trial and has not bought a package yet.");

    public static NotificationText SessionRecapReady(string coachName) => new(
        "ملخص حصتك جاهز 💪",
        $"سجّل كابتن {coachName} حصتك. شوف رفعت كام وإيه اللي اتحسن.",
        "Your session recap is ready 💪",
        $"Coach {coachName} logged your session. See what you lifted and what went up.");

    public static NotificationText SessionConfirmRequest() => new(
        "أكّد حصتك",
        "سجّل مدربك حصة تدريبية لك. اضغط للتأكيد.",
        "Confirm your session",
        "Your coach logged a training session. Tap to confirm.");

    /// <summary>The coach has no review list and cannot settle it: the desk does.</summary>
    public static NotificationText SessionDisputedForCoach(string memberName) => new(
        "اعتراض على حصة",
        $"أفاد {memberName} بأن حصة سجلتها لم تتم. سيراجعها الاستقبال.",
        "Session disputed",
        $"{memberName} says a session you logged did not happen. The front desk will check it.");

    /// <summary>The answer to the member's objection: without it they never knew what became of it.</summary>
    public static NotificationText SessionReversedForMember() => new(
        "الحصة اتلغت",
        "الحصة اللي قلت إنك ماحضرتهاش اتلغت ورجعت لباقتك.",
        "Session taken back",
        "The session you said you did not attend was taken back and returned to your package.");

    /// <summary>The desk asked and the session did happen. Said kindly: the member may simply have forgotten it.</summary>
    public static NotificationText SessionKeptForMember() => new(
        "راجعنا الحصة اللي سألت عنها",
        "الاستقبال راجع الحصة واتأكد إنها تمت، فهي محسوبة من باقتك. دوس تشوف معادها وتفاصيلها، ولو لسه عندك سؤال كلّم الاستقبال.",
        "We checked the session you asked about",
        "Reception checked and the session did take place, so it stays counted in your package. Tap to see when it was. If something still looks wrong, please talk to reception.");

    /// <summary>The coach heard of the objection, so he hears how it ended. No word on who was right.</summary>
    public static NotificationText SessionKeptForCoach(string memberName) => new(
        "الحصة متأكدة",
        $"الاستقبال راجع حصتك مع {memberName} اللي كان عليها اعتراض، واتأكد إنها تمت. الحصة محسوبة.",
        "Session confirmed",
        $"Reception checked your session with {memberName} that was objected to: it took place, and it counts.");

    public static NotificationText SessionReversedForCoach(string memberName) => new(
        "حصة اتلغت بعد اعتراض",
        $"الاستقبال راجع اعتراض {memberName} وألغى الحصة، فهي مش محسوبة.",
        "Session taken back",
        $"Reception checked the objection of {memberName} and took the session back: it does not count.");

    /// <summary>A session recorded by mistake: said to the member with its day and who corrected it.</summary>
    public static NotificationText SessionTakenBackForMember(string coachName, SessionTakenBack back)
    {
        var (byAr, byEn) = back.ByCoach ? ($"كابتن {coachName}", $"Coach {coachName}") : ("الاستقبال", "the front desk");
        return new(
            "حصة رجعت لباقتك",
            $"اتلغت حصة {DayText.Arabic(back.Day)} مع كابتن {coachName}، ورجعت لباقتك. التعديل من {byAr}.",
            "A session is back in your package",
            $"Your session on {DayText.English(back.Day)} with Coach {coachName} was removed and returned to your package by {byEn}.");
    }

    /// <summary>The desk took back a session the coach recorded.</summary>
    public static NotificationText SessionTakenBackForCoach(string memberName, SessionTakenBack back)
    {
        var hasReason = !string.IsNullOrWhiteSpace(back.Reason);
        return new(
            "حصة اتلغت",
            $"الاستقبال لغى حصة {memberName} يوم {DayText.Arabic(back.Day)}، ورجعت للباقة.{(hasReason ? $" السبب: {back.Reason}" : "")}",
            "Session taken back",
            $"Reception took back {memberName}'s session on {DayText.English(back.Day)}: it does not count.{(hasReason ? $" Reason: {back.Reason}" : "")}");
    }

    public static NotificationText SessionDisputed(string memberName) => new(
        "اعتراض على حصة",
        $"أفاد {memberName} بأن حصة مسجلة لم تتم. راجعها من قائمة المراجعة.",
        "Session disputed",
        $"{memberName} says a logged session did not happen. Review it in the review list.");
}
