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

    public static NotificationText RenewalReminderForMember(string coachName, int remaining) => new(
        $"باقي {ArabicCount.Sessions(remaining)} في باقتك",
        $"باقي {ArabicCount.Sessions(remaining)} مع كابتن {coachName}. التجديد من صفحة باقاتك أو عند الاستقبال.",
        $"{English(remaining)} left in your package",
        $"You have {English(remaining)} left with Coach {coachName}. Renew from your packages page or at the desk.");

    /// <summary>The day they stop coming, unless the next package is there (then it is not sent).</summary>
    public static NotificationText PackageFinishedForMember(string coachName) => new(
        "باقتك خلصت",
        $"خلصت حصص باقتك مع كابتن {coachName}. التجديد من صفحة باقاتك أو عند الاستقبال.",
        "Your package is finished",
        $"You have used all the sessions of your package with Coach {coachName}. Renew from your packages page or at the desk.");

    public static NotificationText PackageFinishedForCoach(string memberName) => new(
        $"باقة {memberName} خلصت",
        "آخر حصة اتسجّلت ومفيش باقة جديدة لسه. ده وقت الكلام عن التجديد.",
        $"{memberName}'s package is finished",
        "The last session is recorded and there is no new package yet. A good time to talk about renewing.");

    private static string English(int sessions) => sessions == 1 ? "1 session" : $"{sessions.ToString(Inv)} sessions";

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
        $"الحصة الجاية آخر حصة مجانية لـ {memberName}. ده وقت عرض الباقات.",
        "Last free session",
        $"{memberName}'s next session is their last free one. Time to offer a package.");

    public static NotificationText TrialFinished(string memberName) => new(
        "خلصت الحصص التجريبية",
        $"{memberName}: الحصص التجريبية خلصت، ولسه مفيش باقة.",
        "Trial finished",
        $"{memberName} finished the free trial and has not bought a package yet.");

    public static NotificationText SessionRecapReady(string coachName) => new(
        "ملخص حصتك جاهز 💪",
        $"حصتك مع كابتن {coachName} اتسجّلت: رفعت كام، وإيه اللي اتحسن.",
        "Your session recap is ready 💪",
        $"Coach {coachName} logged your session. See what you lifted and what went up.");

    public static NotificationText SessionConfirmRequest(string coachName) => new(
        "أكّد حصتك",
        $"حصة مع كابتن {coachName} اتسجّلت لك. محتاجة تأكيدك إنها حصلت.",
        "Confirm your session",
        $"Coach {coachName} logged a session for you. Tap to confirm it took place.");

    /// <summary>The coach has no review list and cannot settle it: the desk does.</summary>
    public static NotificationText SessionDisputedForCoach(string memberName) => new(
        "اعتراض على حصة",
        $"اعتراض من {memberName} على حصة اتسجّلت معاك. الاستقبال هيراجعها.",
        "Session disputed",
        $"{memberName} says a session you logged did not happen. The front desk will check it.");

    public static NotificationText SessionDisputeTakenBack(string memberName) => new(
        "الاعتراض اتسحب",
        $"الحصة اللي كان عليها اعتراض من {memberName} اتأكدت. مفيش مراجعة مطلوبة.",
        "Objection taken back",
        $"{memberName} confirmed the session after all. There is nothing to review.");

    /// <summary>The answer to the member's objection: without it they never knew what became of it.</summary>
    public static NotificationText SessionReversedForMember() => new(
        "الحصة اتلغت",
        "الحصة اللي قلت إنك ماحضرتهاش اترجّعت، ومش محسوبة من باقتك.",
        "Session taken back",
        "The session you said you did not attend was taken back and does not count in your package.");

    /// <summary>The desk asked and the session did happen. Said kindly: the member may simply have forgotten it.</summary>
    public static NotificationText SessionKeptForMember() => new(
        "راجعنا الحصة اللي سألت عنها",
        "الاستقبال راجع الحصة واتأكد إنها تمت، فهي محسوبة من باقتك. معادها وتفاصيلها هنا، ولو لسه عندك سؤال الاستقبال موجود.",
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

    /// <summary>
    /// A session recorded by mistake: said to the member with its day and who corrected it. "Does not count" and
    /// not "is back": the rest of its package may have been cancelled, and then nothing goes back to it.
    /// </summary>
    public static NotificationText SessionTakenBackForMember(string coachName, SessionTakenBack back)
    {
        var (byAr, byEn) = back.ByCoach ? ($"كابتن {coachName}", $"Coach {coachName}") : ("الاستقبال", "the front desk");
        return new(
            "حصة اترجّعت",
            $"حصة {DayText.Arabic(back.Day)} مع كابتن {coachName} اترجّعت، ومش محسوبة من باقتك. التعديل من {byAr}.",
            "A session was taken back",
            $"Your session on {DayText.English(back.Day)} with Coach {coachName} was taken back by {byEn} and does not count in your package.");
    }

    /// <summary>The desk took back a session the coach recorded.</summary>
    public static NotificationText SessionTakenBackForCoach(string memberName, SessionTakenBack back)
    {
        var hasReason = !string.IsNullOrWhiteSpace(back.Reason);
        return new(
            "حصة اترجّعت",
            $"الاستقبال رجّع حصة {memberName} يوم {DayText.Arabic(back.Day)}، فهي مش محسوبة.{(hasReason ? $" السبب: {back.Reason}" : "")}",
            "Session taken back",
            $"Reception took back {memberName}'s session on {DayText.English(back.Day)}: it does not count.{(hasReason ? $" Reason: {back.Reason}" : "")}");
    }

    public static NotificationText SessionDisputed(string memberName) => new(
        "اعتراض على حصة",
        $"اعتراض من {memberName} على حصة متسجّلة. مكانها قايمة المراجعة.",
        "Session disputed",
        $"{memberName} says a logged session did not happen. Review it in the review list.");
}
